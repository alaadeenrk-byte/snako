import {randomBytes, scryptSync, timingSafeEqual} from 'crypto';

import {FieldValue, getFirestore, Timestamp} from 'firebase-admin/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

import {requireAdmin} from './guest_reminders';
import {isAdminSession} from './partner_setup';

// Owner mode (partner app): purchases, daily money, workers, reports and
// zakat. The owner opens it with a PIN. The PIN is kept here only as a hash;
// a correct PIN opens a short session that the Firestore rules require, so a
// cashier using the same account cannot read the books.

const REGION = 'europe-west1';
// Looked up on use: the app is initialised in index.ts after imports load.
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});

export const OWNER_SESSION_MS = 4 * 3600_000;
export const MAX_PIN_TRIES = 5;
export const PIN_LOCK_MS = 10 * 60_000;
/** Each new lock lasts twice as long as the last one, up to a day. */
export const MAX_PIN_LOCK_MS = 24 * 3600_000;

export function lockDurationMs(locksBefore: number): number {
  return Math.min(PIN_LOCK_MS * 2 ** Math.max(0, locksBefore), MAX_PIN_LOCK_MS);
}

export function isValidPin(pin: unknown): pin is string {
  return typeof pin === 'string' && /^\d{4,6}$/.test(pin);
}

export function hashPin(pin: string, salt: string): string {
  return scryptSync(pin, salt, 32).toString('hex');
}

export function pinMatches(pin: string, salt: string, hash: string): boolean {
  const a = Buffer.from(hashPin(pin, salt), 'hex');
  const b = Buffer.from(hash, 'hex');
  return a.length === b.length && timingSafeEqual(a, b);
}

async function requireOwnerStore(request: {auth?: {uid: string; token: Record<string, unknown>}}) {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  if (isAdminSession(request.auth)) {
    throw new HttpsError('permission-denied', 'Owner mode is only for the store owner.');
  }
  const store = await db.collection('restaurants').doc(uid).get();
  if (!store.exists || store.get('ownerModeEnabled') !== true) {
    throw new HttpsError('failed-precondition', 'Owner mode is not switched on for this store.');
  }
  return uid;
}

/**
 * Sets the owner PIN: the first time freely, later only with the current PIN.
 * The cashier often knows the store password, so a forgotten PIN is reset by
 * the Snako team (adminResetOwnerPin), never by signing in again.
 */
export const setOwnerPin = onCall({region: REGION}, async (request) => {
  const uid = await requireOwnerStore(request);
  const pin = request.data?.pin;
  if (!isValidPin(pin)) throw new HttpsError('invalid-argument', 'The PIN must be 4 to 6 digits.');
  const secretRef = db.collection('ownerSecrets').doc(uid);
  const secret = await secretRef.get();
  if (secret.exists) {
    const lockedUntil = secret.get('lockedUntil') as Timestamp | null;
    if (lockedUntil && lockedUntil.toMillis() > Date.now()) {
      throw new HttpsError('resource-exhausted', 'Too many wrong PINs. Try again later.');
    }
    const current = request.data?.currentPin;
    const currentOk = isValidPin(current) &&
      pinMatches(current, secret.get('salt'), secret.get('hash'));
    if (!currentOk) {
      await registerWrongPin(secretRef, secret);
      throw new HttpsError('permission-denied', 'Wrong current PIN.');
    }
  }
  const salt = randomBytes(16).toString('hex');
  await secretRef.set({
    hash: hashPin(pin, salt), salt, failed: 0, locks: 0, wrongSinceOpen: 0,
    lockedUntil: null, updatedAt: FieldValue.serverTimestamp(),
  });
  await db.collection('restaurants').doc(uid).update({ownerPinSet: true});
  return {ok: true};
});

/** Checks the PIN and opens owner mode for a few hours. */
export const openOwnerSession = onCall({region: REGION}, async (request) => {
  const uid = await requireOwnerStore(request);
  const pin = request.data?.pin;
  const secretRef = db.collection('ownerSecrets').doc(uid);
  const secret = await secretRef.get();
  if (!secret.exists) throw new HttpsError('failed-precondition', 'Set your owner PIN first.');
  const lockedUntil = secret.get('lockedUntil') as Timestamp | null;
  if (lockedUntil && lockedUntil.toMillis() > Date.now()) {
    const minutes = Math.ceil((lockedUntil.toMillis() - Date.now()) / 60_000);
    throw new HttpsError('resource-exhausted', `Too many wrong PINs. Try again in ${minutes} min.`);
  }
  if (!isValidPin(pin) || !pinMatches(pin, secret.get('salt'), secret.get('hash'))) {
    await registerWrongPin(secretRef, secret);
    throw new HttpsError('permission-denied', 'Wrong PIN.');
  }
  const expiresAt = Timestamp.fromMillis(Date.now() + OWNER_SESSION_MS);
  const lastOpenedAt = secret.get('lastOpenedAt') as Timestamp | undefined;
  const wrongTries = Number(secret.get('wrongSinceOpen') ?? 0);
  await secretRef.update({
    failed: 0, locks: 0, wrongSinceOpen: 0, lockedUntil: null,
    lastOpenedAt: FieldValue.serverTimestamp(),
  });
  await db.collection('ownerSessions').doc(uid).set({expiresAt, openedAt: FieldValue.serverTimestamp()});
  // The owner sees if someone tried PINs since they last opened owner mode.
  return {
    expiresAt: expiresAt.toMillis(),
    wrongTries,
    lastOpenedAt: lastOpenedAt?.toMillis() ?? null,
  };
});

/** Counts a wrong PIN; every 5 in a row lock owner mode, longer each time. */
async function registerWrongPin(
  secretRef: FirebaseFirestore.DocumentReference,
  secret: FirebaseFirestore.DocumentSnapshot,
) {
  const failed = Number(secret.get('failed') ?? 0) + 1;
  const wrongSinceOpen = FieldValue.increment(1);
  if (failed < MAX_PIN_TRIES) {
    await secretRef.update({failed, wrongSinceOpen});
    return;
  }
  const locks = Number(secret.get('locks') ?? 0);
  await secretRef.update({
    failed: 0,
    locks: locks + 1,
    wrongSinceOpen,
    lockedUntil: Timestamp.fromMillis(Date.now() + lockDurationMs(locks)),
  });
}

/**
 * Admin panel: the owner forgot the PIN. Removes it (the books are kept) and
 * closes any open session; the owner then creates a new PIN in the app.
 */
export const adminResetOwnerPin = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const userId = String(request.data?.userId ?? '').trim();
  if (!userId) throw new HttpsError('invalid-argument', 'Choose a partner.');
  const storeRef = db.collection('restaurants').doc(userId);
  if (!(await storeRef.get()).exists) {
    throw new HttpsError('failed-precondition', 'This partner has not set up the store yet.');
  }
  const batch = db.batch();
  batch.delete(db.collection('ownerSecrets').doc(userId));
  batch.delete(db.collection('ownerSessions').doc(userId));
  batch.update(storeRef, {ownerPinSet: false});
  batch.create(db.collection('adminLog').doc(), {
    action: 'owner_pin_reset',
    uid: userId,
    by: String(request.auth?.token.email ?? ''),
    at: FieldValue.serverTimestamp(),
  });
  await batch.commit();
  return {ok: true};
});

/** Locks owner mode again (the owner leaves it). */
export const closeOwnerSession = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  await db.collection('ownerSessions').doc(uid).delete();
  return {ok: true};
});

/** Admin panel: switches owner mode on or off for one store. */
export const adminSetOwnerMode = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const userId = String(request.data?.userId ?? '').trim();
  const enabled = request.data?.enabled === true;
  if (!userId) throw new HttpsError('invalid-argument', 'Choose a partner.');
  const user = await db.collection('users').doc(userId).get();
  if (!user.exists || user.get('userType') !== 'restaurant') {
    throw new HttpsError('failed-precondition', 'Only partner (restaurant) accounts have an owner mode.');
  }
  const storeRef = db.collection('restaurants').doc(userId);
  if (!(await storeRef.get()).exists) {
    throw new HttpsError('failed-precondition', 'This partner has not set up the store yet.');
  }
  const batch = db.batch();
  batch.update(storeRef, {ownerModeEnabled: enabled});
  batch.update(user.ref, {ownerMode: enabled});
  batch.create(db.collection('adminLog').doc(), {
    action: enabled ? 'owner_mode_on' : 'owner_mode_off',
    uid: userId,
    name: user.get('name') ?? null,
    by: String(request.auth?.token.email ?? ''),
    at: FieldValue.serverTimestamp(),
  });
  await batch.commit();
  return {enabled};
});
