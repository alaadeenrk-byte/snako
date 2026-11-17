import {createHash} from 'crypto';
import {getAuth} from 'firebase-admin/auth';
import {FieldValue, getFirestore} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {
  onDocumentCreated,
  onDocumentUpdated,
} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

// Partners (stores) and drivers are approved on sign-up and wait in the admin
// panel's "To check" list. An admin can block an account with a reason; the
// user may then correct their information (and add photos) to come back.
// The third block bans the account for good: its data is deleted, its sign-in
// is disabled, and its email and phone go on a banned list (stored only as
// SHA-256 fingerprints) so they can never register again.

const REGION = 'europe-west1';
const REVIEWED_TYPES = new Set(['driver', 'restaurant']);
export const MAX_BLOCKS = 3;

export function normalizeEmail(email: unknown): string | null {
  if (typeof email !== 'string') return null;
  const value = email.trim().toLowerCase();
  return value.includes('@') ? value : null;
}

// Algerian numbers in one form: 0XXXXXXXXX (also accepts +213 / 00213).
export function normalizePhone(phone: unknown): string | null {
  if (typeof phone !== 'string') return null;
  let digits = phone.replace(/\D/g, '');
  if (digits.startsWith('00213')) digits = digits.slice(5);
  else if (digits.startsWith('213')) digits = digits.slice(3);
  if (!digits.startsWith('0')) digits = `0${digits}`;
  return digits.length >= 9 && digits.length <= 11 ? digits : null;
}

export function identityKey(kind: 'email' | 'phone', value: string): string {
  return createHash('sha256').update(`${kind}:${value}`).digest('hex');
}

async function bannedIdentity(email: unknown, phone: unknown): Promise<boolean> {
  const db = getFirestore();
  const keys: string[] = [];
  const e = normalizeEmail(email);
  const p = normalizePhone(phone);
  if (e) keys.push(identityKey('email', e));
  if (p) keys.push(identityKey('phone', p));
  if (keys.length === 0) return false;
  const snapshots = await db.getAll(...keys.map((k) => db.collection('bannedIdentities').doc(k)));
  return snapshots.some((s) => s.exists);
}

async function deleteAccountData(userId: string, userType: unknown) {
  const db = getFirestore();
  if (userType === 'restaurant') {
    const menu = await db.collection('menuItems').where('restaurantId', '==', userId).get();
    const batch = db.batch();
    menu.docs.forEach((item) => batch.delete(item.ref));
    await batch.commit();
    await db.recursiveDelete(db.collection('restaurants').doc(userId));
  }
  if (userType === 'driver') await db.recursiveDelete(db.collection('drivers').doc(userId));
  await db.recursiveDelete(db.collection('users').doc(userId));
}

// Disables sign-in (keeping the email taken, so it cannot be registered
// again) and signs the user out everywhere.
async function lockSignIn(userId: string) {
  try {
    await getAuth().updateUser(userId, {disabled: true});
    await getAuth().revokeRefreshTokens(userId);
  } catch (error) {
    logger.warn(`Could not disable sign-in for ${userId}`, error);
  }
}

async function banPermanently(userId: string, user: FirebaseFirestore.DocumentData, reason: string) {
  const db = getFirestore();
  const batch = db.batch();
  const email = normalizeEmail(user.email);
  const phone = normalizePhone(user.phone);
  for (const [kind, value] of [['email', email], ['phone', phone]] as const) {
    if (!value) continue;
    batch.set(db.collection('bannedIdentities').doc(identityKey(kind, value)), {
      kind,
      userType: user.userType ?? null,
      bannedAt: FieldValue.serverTimestamp(),
    });
  }
  batch.set(db.collection('bannedAccounts').doc(userId), {
    name: user.name ?? '',
    userType: user.userType ?? null,
    reason,
    blockCount: MAX_BLOCKS,
    bannedAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();
  await lockSignIn(userId);
  await deleteAccountData(userId, user.userType);
}

export const autoApproveNewAccount = onDocumentCreated(
  {document: 'users/{userId}', region: REGION},
  async (event) => {
    const user = event.data?.data();
    if (!user) return;
    const userId = event.params.userId;

    // A banned email or phone can never come back, in any Snako app.
    if (await bannedIdentity(user.email, user.phone)) {
      await lockSignIn(userId);
      await deleteAccountData(userId, user.userType);
      return;
    }

    if (!REVIEWED_TYPES.has(user.userType)) return;
    if (user.isApproved === true || user.rejected === true) return;

    const db = getFirestore();
    await db.collection('users').doc(userId).update({
      isApproved: true,
      needsReview: true,
      autoApprovedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    await db.collection('notifications').doc(`account-approved-${userId}`).set({
      userId,
      type: 'system',
      read: false,
      title: 'تمت الموافقة على حسابك',
      message: user.userType === 'driver'
        ? 'مرحبا بك في سناكو! حسابك مفعّل ويمكنك البدء في التوصيل الآن. سيراجع فريقنا معلوماتك، وأي معلومات غير صحيحة تؤدي إلى إيقاف الحساب.'
        : 'مرحبا بك في سناكو! حسابك مفعّل ويمكنك إعداد محلك واستقبال الطلبات الآن. سيراجع فريقنا معلوماتك، وأي معلومات غير صحيحة تؤدي إلى إيقاف الحساب.',
      createdAt: FieldValue.serverTimestamp(),
    });
  },
);

// Counts blocks, bans on the third, and tells the user what happened.
export const notifyAccountBlockChange = onDocumentUpdated(
  {document: 'users/{userId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    const userId = event.params.userId;
    const db = getFirestore();

    // A phone number added later (for example after Google sign-up) is
    // checked against the banned list too.
    if (before.phone !== after.phone && await bannedIdentity(null, after.phone)) {
      await lockSignIn(userId);
      await deleteAccountData(userId, after.userType);
      return;
    }

    if (!REVIEWED_TYPES.has(after.userType)) return;
    const blocked = before.rejected !== true && after.rejected === true;
    const unblocked = before.rejected === true && after.rejected !== true &&
      after.isApproved === true;
    if (!blocked && !unblocked) return;

    const reason = typeof after.blockReason === 'string' ? after.blockReason.trim() : '';
    if (blocked) {
      const count = Number(before.blockCount ?? 0) + 1;
      if (count >= MAX_BLOCKS) {
        await banPermanently(userId, after, reason);
        return;
      }
      await db.collection('users').doc(userId).update({
        blockCount: count,
        lastBlockedAt: FieldValue.serverTimestamp(),
      });
      await db.collection('notifications').add({
        userId,
        type: 'system',
        read: false,
        title: `تم إيقاف حسابك (${count}/${MAX_BLOCKS})`,
        message: `أوقف فريق سناكو حسابك${reason ? `: ${reason}.` : '.'} صحّح معلوماتك وأضف صورا من التطبيق لاستعادة حسابك. تنبيه: الإيقاف الثالث يحذف الحساب نهائيا.`,
        createdAt: FieldValue.serverTimestamp(),
      });
      return;
    }

    // The user corrected their own information: no "reviewed" message.
    if (after.reactivatedBy === 'user') return;
    await db.collection('notifications').add({
      userId,
      type: 'system',
      read: false,
      title: 'تم تفعيل حسابك من جديد',
      message: 'راجع فريق سناكو حسابك وأعاد تفعيله. يمكنك استعمال التطبيق من جديد.',
      createdAt: FieldValue.serverTimestamp(),
    });
  },
);

// A blocked partner or driver sends corrected information (and optional
// photos of their store or vehicle). The account works again right away and
// goes back to the admin's "To check" list.
export const resubmitAccountInfo = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const db = getFirestore();
  const ref = db.collection('users').doc(uid);
  const snapshot = await ref.get();
  const user = snapshot.data();
  if (!user || !REVIEWED_TYPES.has(user.userType)) {
    throw new HttpsError('failed-precondition', 'Only partners and drivers can do this.');
  }
  if (user.rejected !== true) throw new HttpsError('failed-precondition', 'This account is not blocked.');
  if (user.banned === true || Number(user.blockCount ?? 0) >= MAX_BLOCKS) {
    throw new HttpsError('permission-denied', 'This account is banned.');
  }

  const data = (request.data ?? {}) as Record<string, unknown>;
  const name = typeof data.name === 'string' ? data.name.trim() : '';
  const phone = normalizePhone(data.phone);
  if (name.length < 2 || name.length > 80) throw new HttpsError('invalid-argument', 'Enter your real name.');
  if (!phone) throw new HttpsError('invalid-argument', 'Enter a valid phone number.');
  if (await bannedIdentity(null, phone)) throw new HttpsError('permission-denied', 'This phone number is banned.');

  const changes: Record<string, unknown> = {
    name,
    phone,
    isApproved: true,
    rejected: false,
    needsReview: true,
    blockReason: FieldValue.delete(),
    reactivatedBy: 'user',
    resubmittedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (user.userType === 'driver') {
    const vehicleType = typeof data.vehicleType === 'string' ? data.vehicleType.trim() : '';
    const licenseNumber = typeof data.licenseNumber === 'string' ? data.licenseNumber.trim() : '';
    if (!vehicleType || !licenseNumber) {
      throw new HttpsError('invalid-argument', 'Enter your vehicle type and license number.');
    }
    changes.vehicleType = vehicleType.slice(0, 40);
    changes.licenseNumber = licenseNumber.slice(0, 40);
  }
  const prefix = 'https://firebasestorage.googleapis.com/v0/b/';
  const photos = Array.isArray(data.photos)
    ? data.photos.filter((p): p is string =>
      typeof p === 'string' && p.startsWith(prefix) &&
      p.includes(encodeURIComponent(`review_photos/${uid}/`))).slice(0, 6)
    : [];
  if (photos.length > 0) changes.reviewPhotos = photos;
  await ref.update(changes);
  return {ok: true};
});

// Lets the sign-up screens refuse a banned email or phone before an account
// is created (the server enforces it again after creation).
export const checkIdentityBanned = onCall({region: REGION}, async (request) => {
  const data = (request.data ?? {}) as Record<string, unknown>;
  return {banned: await bannedIdentity(data.email, data.phone)};
});
