import {getAuth} from 'firebase-admin/auth';
import {FieldValue, getFirestore} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

import {requireAdmin} from './guest_reminders';

// Admins set up a partner's store for them (registration details, menu,
// photos, hours) in the real partner app: the admin panel signs the admin in
// as that partner in a new tab, marked as an "admin session". The partner is
// then asked to review and confirm. Every session is logged.

const REGION = 'europe-west1';
// Looked up on use: the app is initialised in index.ts after imports load.
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});
const PARTNER_SITE = 'https://food-delivery-mvp-2026-restaurant.web.app';

/** True when this sign-in came from the admin panel's "Set up store". */
export function isAdminSession(auth: {token: Record<string, unknown>} | undefined): boolean {
  return auth?.token?.snakoAdminSession === true;
}

/**
 * Admin panel: turns the cashier mode (Mode Caisse, in pilot) on or off for
 * one store. Stores cannot set `posEnabled` themselves (Firestore rules);
 * `cashierMode` on the user is a copy the admin panel shows.
 */
export const adminSetCashierMode = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const adminEmail = String(request.auth?.token.email ?? '');
  const userId = String(request.data?.userId ?? '').trim();
  const enabled = request.data?.enabled === true;
  if (!userId) throw new HttpsError('invalid-argument', 'Choose a partner.');
  const user = await db.collection('users').doc(userId).get();
  if (!user.exists || user.get('userType') !== 'restaurant') {
    throw new HttpsError('failed-precondition', 'Only partner (restaurant) accounts have a cashier mode.');
  }
  const storeRef = db.collection('restaurants').doc(userId);
  if (!(await storeRef.get()).exists) {
    throw new HttpsError('failed-precondition', 'This partner has not set up the store yet.');
  }
  const batch = db.batch();
  batch.update(storeRef, {posEnabled: enabled});
  batch.update(user.ref, {cashierMode: enabled});
  batch.create(db.collection('adminLog').doc(), {
    action: enabled ? 'cashier_mode_on' : 'cashier_mode_off',
    uid: userId,
    name: user.get('name') ?? null,
    by: adminEmail,
    at: FieldValue.serverTimestamp(),
  });
  await batch.commit();
  return {enabled};
});

/** Admin panel: opens a partner's account for the admin, in a new tab. */
export const adminOpenPartnerAccount = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const adminEmail = String(request.auth?.token.email ?? '');
  const userId = String(request.data?.userId ?? '').trim();
  if (!userId) throw new HttpsError('invalid-argument', 'Choose a partner.');
  const userRef = db.collection('users').doc(userId);
  const user = await userRef.get();
  if (!user.exists) throw new HttpsError('not-found', 'This account no longer exists.');
  if (user.get('userType') !== 'restaurant') {
    throw new HttpsError('failed-precondition', 'Only partner (restaurant) accounts can be set up.');
  }
  if (user.get('banned') === true) {
    throw new HttpsError('failed-precondition', 'This account is banned.');
  }

  let token: string;
  try {
    token = await getAuth().createCustomToken(userId, {
      snakoAdminSession: true,
      snakoAdmin: adminEmail,
    });
  } catch (error) {
    logger.error('Could not create the admin session token', {error: String(error)});
    throw new HttpsError(
      'failed-precondition',
      'Firebase could not open this account. In Google Cloud > IAM, give the Cloud Functions service account the role "Service Account Token Creator", then try again.',
    );
  }

  await userRef.set({
    adminSetup: {
      status: 'in_progress',
      by: adminEmail,
      startedAt: FieldValue.serverTimestamp(),
    },
  }, {merge: true});
  await db.collection('adminLog').add({
    action: 'partner_setup_open',
    uid: userId,
    name: user.get('name') ?? null,
    by: adminEmail,
    at: FieldValue.serverTimestamp(),
  });
  // The token goes in the URL fragment, which browsers never send to a server.
  return {url: `${PARTNER_SITE}/#/admin-session?token=${encodeURIComponent(token)}`};
});

/** Partner app, admin session: the admin finished; ask the partner to review. */
export const finishPartnerSetup = onCall({region: REGION}, async (request) => {
  if (!request.auth || !isAdminSession(request.auth)) {
    throw new HttpsError('permission-denied', 'Only an admin session can finish a setup.');
  }
  const userId = request.auth.uid;
  const adminEmail = String(request.auth.token.snakoAdmin ?? '');
  const note = String(request.data?.note ?? '').trim().slice(0, 500);
  await db.collection('users').doc(userId).set({
    adminSetup: {
      status: 'waiting',
      by: adminEmail,
      finishedAt: FieldValue.serverTimestamp(),
      ...(note ? {note} : {}),
    },
  }, {merge: true});
  await db.collection('notifications').add({
    userId,
    type: 'system',
    target: 'home',
    read: false,
    isRead: false,
    title: 'جهّز فريق سناكو متجرك',
    message: 'أضاف فريق سناكو معلومات متجرك وقائمتك. راجع الأطباق والأسعار وأوقات العمل، ثم اضغط "تأكيد" في لوحة التحكم.' +
      (note ? `\n${note}` : ''),
    createdAt: FieldValue.serverTimestamp(),
  });
  await db.collection('adminLog').add({
    action: 'partner_setup_finish',
    uid: userId,
    by: adminEmail,
    at: FieldValue.serverTimestamp(),
  });
  return {ok: true};
});

/** Partner app: the partner reviewed what the admin set up and confirms it. */
export const confirmPartnerSetup = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  if (isAdminSession(request.auth)) {
    throw new HttpsError('permission-denied', 'The partner confirms, not the admin.');
  }
  const userRef = db.collection('users').doc(request.auth.uid);
  const user = await userRef.get();
  if (user.get('adminSetup.status') !== 'waiting') return {ok: false};
  await userRef.set({
    adminSetup: {status: 'confirmed', confirmedAt: FieldValue.serverTimestamp()},
  }, {merge: true});
  await db.collection('adminLog').add({
    action: 'partner_setup_confirm',
    uid: request.auth.uid,
    at: FieldValue.serverTimestamp(),
  });
  return {ok: true};
});
