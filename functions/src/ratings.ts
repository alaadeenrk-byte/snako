import {FieldValue, getFirestore, Timestamp} from 'firebase-admin/firestore';
import {onDocumentWritten} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

import {requireAdmin} from './guest_reminders';

// Ratings after a delivered order. Everyone rates the others they met in that
// order: the customer rates the store (food) and the driver (delivery), the
// store rates the driver and the customer, the driver rates the store and
// the customer. One rating per order and direction, editable once, within
// 48 hours. Scores are computed here so nobody can change their own.
//
//   ratings/{orderId}_{from}_{to}     private: the rater, admins
//   publicReviews/{same id}           stores and drivers: shown on profiles
//                                     (drivers anonymous, stores first name)
//   ratingSummaries/{role}_{id}       score, count, tags (customers: no
//                                     comments, only score and tags)

const REGION = 'europe-west1';
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});

export type Role = 'customer' | 'store' | 'driver';
export const RATE_WINDOW_MS = 48 * 3600_000;
export const MAX_EDITS = 1;
/** Who may rate whom. */
export const ALLOWED: Record<Role, Role[]> = {
  customer: ['store', 'driver'],
  store: ['driver', 'customer'],
  driver: ['store', 'customer'],
};
/** Quick tags each role can pick for each target (keys; apps translate). */
export const TAGS: Record<Role, string[]> = {
  store: ['food_hot', 'tasty', 'good_portion', 'well_packed', 'fast_prep', 'cold_food', 'wrong_order', 'missing_item', 'slow_prep', 'polite', 'rude'],
  driver: ['fast', 'polite', 'careful', 'on_time', 'late', 'rude', 'food_damaged', 'hard_to_reach'],
  customer: ['on_time', 'polite', 'easy_to_find', 'not_there', 'wrong_address', 'rude', 'refused_order'],
};
/** A rating counts in the score with this prior: new profiles start near 4. */
const PRIOR_MEAN = 4;
const PRIOR_WEIGHT = 3;
export const NEW_UNTIL = 5;
const LOW_SCORE = 3;
const LOW_WINDOW = 20;

/** Score from ratings, newest first: recent ones weigh more, and a prior
 * keeps one early bad (or good) rating from deciding everything. */
export function scoreOf(stars: number[], prior = PRIOR_MEAN, priorWeight = PRIOR_WEIGHT): number {
  if (!stars.length) return 0;
  let sum = prior * priorWeight, weight = priorWeight;
  stars.forEach((s, i) => {
    const w = i < 50 ? 1 : 0.5; // the last 50 orders count fully
    sum += s * w;
    weight += w;
  });
  return Math.round((sum / weight) * 10) / 10;
}

/** Average of the last [LOW_WINDOW] ratings when there are enough of them. */
export function recentAverage(stars: number[]): number | null {
  if (stars.length < LOW_WINDOW) return null;
  const last = stars.slice(0, LOW_WINDOW);
  return Math.round((last.reduce((a, b) => a + b, 0) / last.length) * 10) / 10;
}

function roleIn(order: FirebaseFirestore.DocumentData, uid: string): Role | null {
  if (order.customerId === uid) return 'customer';
  if (order.restaurantId === uid) return 'store';
  if (order.driverId === uid) return 'driver';
  return null;
}

function targetOf(order: FirebaseFirestore.DocumentData, role: Role): string | null {
  const id = role === 'customer' ? order.customerId : role === 'store' ? order.restaurantId : order.driverId;
  return typeof id === 'string' && id ? id : null;
}

function deliveredAt(order: FirebaseFirestore.DocumentData): number | null {
  const t = (order.statusAt?.delivered ?? order.actualDeliveryTime ?? order.updatedAt) as Timestamp | undefined;
  return t && typeof t.toMillis === 'function' ? t.toMillis() : null;
}

export const ratingId = (orderId: string, from: Role, to: Role) => `${orderId}_${from}_${to}`;

/** Give or edit (once) a rating for an order you were part of. */
export const submitRating = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '');
  const to = String(request.data?.targetRole ?? '') as Role;
  const stars = Number(request.data?.stars);
  if (!orderId) throw new HttpsError('invalid-argument', 'Choose an order.');
  if (!Number.isInteger(stars) || stars < 1 || stars > 5) {
    throw new HttpsError('invalid-argument', 'Choose 1 to 5 stars.');
  }
  const order = await db.collection('orders').doc(orderId).get();
  if (!order.exists) throw new HttpsError('not-found', 'This order no longer exists.');
  const o = order.data()!;
  const from = roleIn(o, uid);
  if (!from) throw new HttpsError('permission-denied', 'You were not part of this order.');
  if (!ALLOWED[from].includes(to)) throw new HttpsError('invalid-argument', 'You cannot rate this person.');
  if (String(o.status).toLowerCase() !== 'delivered') {
    throw new HttpsError('failed-precondition', 'You can rate once the order is delivered.');
  }
  const at = deliveredAt(o);
  if (at && Date.now() - at > RATE_WINDOW_MS) {
    throw new HttpsError('failed-precondition', 'Ratings are open for 48 hours after delivery.');
  }
  const targetId = targetOf(o, to);
  if (!targetId || targetId === uid) throw new HttpsError('failed-precondition', 'Nobody to rate here.');
  const tags = (Array.isArray(request.data?.tags) ? request.data.tags : [])
    .map(String).filter((t: string) => TAGS[to].includes(t)).slice(0, 6);
  const comment = String(request.data?.comment ?? '').trim().slice(0, 500);

  const ref = db.collection('ratings').doc(ratingId(orderId, from, to));
  // First name of a customer reviewing a store (shown on the store page).
  let raterName: string | null = null;
  if (from === 'customer' && to === 'store') {
    const name = String(o.customerName ?? '').trim();
    raterName = name ? name.split(/\s+/)[0] : null;
  }
  await db.runTransaction(async (tx) => {
    const old = await tx.get(ref);
    if (old.exists) {
      if ((old.get('editCount') ?? 0) >= MAX_EDITS) {
        throw new HttpsError('failed-precondition', 'You already changed this rating once.');
      }
      tx.update(ref, {stars, tags, comment, editCount: FieldValue.increment(1), updatedAt: FieldValue.serverTimestamp()});
    } else {
      tx.set(ref, {
        orderId, raterId: uid, raterRole: from, targetId, targetRole: to, stars, tags, comment, raterName,
        editCount: 0, hidden: false, reported: false, reply: null,
        createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
      });
    }
  });
  return {ok: true, id: ref.id};
});

/** A store answers a review of it, once. */
export const replyToRating = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const id = String(request.data?.ratingId ?? '');
  const text = String(request.data?.text ?? '').trim().slice(0, 500);
  if (!id || !text) throw new HttpsError('invalid-argument', 'Write your answer.');
  const ref = db.collection('ratings').doc(id);
  const r = await ref.get();
  if (!r.exists || r.get('targetId') !== uid || r.get('targetRole') !== 'store') {
    throw new HttpsError('permission-denied', 'You can only answer reviews of your store.');
  }
  if (r.get('reply')) throw new HttpsError('failed-precondition', 'You already answered this review.');
  await ref.update({reply: {text, at: Timestamp.now()}});
  return {ok: true};
});

/** The rated person reports an abusive comment; the Snako team decides. */
export const reportRating = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const id = String(request.data?.ratingId ?? '');
  const reason = String(request.data?.reason ?? '').trim().slice(0, 300);
  const ref = db.collection('ratings').doc(id);
  const r = await ref.get();
  if (!r.exists || r.get('targetId') !== uid) throw new HttpsError('permission-denied', 'You can only report reviews about you.');
  await ref.update({reported: true, reportReason: reason || null, reportedAt: FieldValue.serverTimestamp()});
  return {ok: true};
});

/** Admin panel: hide or show a review (it then leaves or rejoins the score). */
export const adminHideRating = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const id = String(request.data?.ratingId ?? '');
  const hidden = request.data?.hidden === true;
  const ref = db.collection('ratings').doc(id);
  if (!(await ref.get()).exists) throw new HttpsError('not-found', 'Review not found.');
  await ref.update({hidden, reported: false, moderatedAt: FieldValue.serverTimestamp()});
  await db.collection('adminLog').add({
    action: hidden ? 'rating_hidden' : 'rating_shown', ratingId: id,
    by: String(request.auth?.token.email ?? ''), at: FieldValue.serverTimestamp(),
  });
  return {hidden};
});

/** Keeps the public copy, the score and the profile fields up to date. */
export const syncRating = onDocumentWritten({document: 'ratings/{id}', region: REGION}, async (event) => {
  const after = event.data?.after;
  const before = event.data?.before;
  const r = (after?.exists ? after.data() : before?.data()) as FirebaseFirestore.DocumentData | undefined;
  if (!r) return;
  const id = event.params.id;
  const pub = db.collection('publicReviews').doc(id);
  // Public copy for store and driver profiles; customers' reviews stay private.
  if (after?.exists && !r.hidden && (r.targetRole === 'store' || r.targetRole === 'driver')) {
    await pub.set({
      targetId: r.targetId, targetRole: r.targetRole, raterRole: r.raterRole,
      // Drivers are rated anonymously; store reviews show a first name.
      raterName: r.targetRole === 'store' ? (r.raterName ?? null) : null,
      stars: r.stars, tags: r.tags ?? [], comment: r.comment ?? '', reply: r.reply ?? null,
      createdAt: r.createdAt ?? FieldValue.serverTimestamp(), updatedAt: r.updatedAt ?? FieldValue.serverTimestamp(),
    });
  } else {
    await pub.delete();
  }
  await recomputeSummary(r.targetRole as Role, r.targetId as string);
});

/** Newest ratings read to compute a score: older ones barely move it (they
 * already count half), and reading all of them made a busy store's every
 * new rating read its whole history. */
export const SCORE_WINDOW = 500;

export async function recomputeSummary(role: Role, targetId: string): Promise<void> {
  const shown = db.collection('ratings')
    .where('targetId', '==', targetId).where('targetRole', '==', role).where('hidden', '==', false);
  const [snap, counted] = await Promise.all([
    shown.orderBy('createdAt', 'desc').limit(SCORE_WINDOW).get(),
    shown.count().get(),
  ]);
  const rows = snap.docs.map((d) => d.data());
  const stars = rows.map((r) => Number(r.stars));
  const count = Math.max(counted.data().count, stars.length);
  const tags: Record<string, number> = {};
  for (const r of rows) for (const t of (r.tags ?? []) as string[]) tags[t] = (tags[t] ?? 0) + 1;
  const score = scoreOf(stars);
  const recent = recentAverage(stars);
  await db.collection('ratingSummaries').doc(`${role}_${targetId}`).set({
    targetId, role, score, count, tags,
    isNew: count < NEW_UNTIL,
    recentAverage: recent,
    flagged: recent !== null && recent < LOW_SCORE,
    updatedAt: FieldValue.serverTimestamp(),
  });
  // The profile fields the apps already show.
  if (role === 'store') {
    await db.collection('restaurants').doc(targetId).set({rating: score, reviewCount: count}, {merge: true});
  } else if (role === 'driver') {
    await db.collection('drivers').doc(targetId).set({rating: score, totalRatings: count}, {merge: true});
  }
}
