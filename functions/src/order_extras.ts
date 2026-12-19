import {FieldValue, Timestamp, getFirestore} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {onDocumentCreated} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';

// Order extras: why an order was cancelled (or never answered), a store's
// special price for one order, and telling customers about store offers.

const REGION = 'europe-west1';
const db = () => getFirestore();
const DAY = 24 * 3600 * 1000;

type ReasonKind = 'customer_cancel' | 'store_cancel' | 'store_no_answer';
const KINDS = new Set<ReasonKind>(['customer_cancel', 'store_cancel', 'store_no_answer']);

/** The customer or the store says why an order was cancelled / not answered. */
export const submitCancellationReason = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '').trim();
  const kind = String(request.data?.kind ?? '') as ReasonKind;
  const reason = String(request.data?.reason ?? '').trim();
  if (!orderId || !KINDS.has(kind)) throw new HttpsError('invalid-argument', 'Unknown order or reason type.');
  if (reason.length < 2 || reason.length > 1000) {
    throw new HttpsError('invalid-argument', 'Write a short reason.');
  }
  const orderRef = db().collection('orders').doc(orderId);
  const order = (await orderRef.get()).data();
  if (!order) throw new HttpsError('not-found', 'Order not found.');
  const isCustomer = order.customerId === uid;
  const isStore = order.restaurantId === uid;
  if ((kind === 'customer_cancel' && !isCustomer) || (kind !== 'customer_cancel' && !isStore)) {
    throw new HttpsError('permission-denied', 'This is not your order.');
  }
  if (String(order.status ?? '').toLowerCase() !== 'cancelled') {
    throw new HttpsError('failed-precondition', 'This order is not cancelled.');
  }
  if (kind === 'store_no_answer' && order.cancelReason !== 'restaurant_no_response') {
    throw new HttpsError('failed-precondition', 'This order was not closed for no answer.');
  }
  await db().collection('cancellationReasons').doc(`${orderId}_${kind}`).set({
    orderId,
    kind,
    reason,
    userId: uid,
    customerId: order.customerId ?? null,
    customerName: order.customerName ?? null,
    restaurantId: order.restaurantId ?? null,
    restaurantName: order.restaurantName ?? null,
    total: Number(order.total ?? 0) || 0,
    orderCreatedAt: order.createdAt ?? null,
    createdAt: FieldValue.serverTimestamp(),
  });
  await orderRef.update({[`reasons.${kind}`]: reason});
  return {saved: true};
});

const EDITABLE_STATUSES = new Set(['pending', 'confirmed', 'preparing', 'ready']);

/**
 * A store gives one customer a special price on one order: it types the new
 * food price and delivery fee. Only lowering is allowed; the first original
 * prices are kept, and the customer is told.
 */
export const setOrderSpecialPrice = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '').trim();
  const subtotal = Number(request.data?.subtotal);
  const deliveryFee = Number(request.data?.deliveryFee);
  const note = String(request.data?.note ?? '').trim().slice(0, 300);
  if (!orderId || !Number.isFinite(subtotal) || !Number.isFinite(deliveryFee) || subtotal < 0 || deliveryFee < 0) {
    throw new HttpsError('invalid-argument', 'Enter valid prices.');
  }
  const orderRef = db().collection('orders').doc(orderId);
  const result = await db().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(orderRef);
    const order = snapshot.data();
    if (!order) throw new HttpsError('not-found', 'Order not found.');
    if (order.restaurantId !== uid) throw new HttpsError('permission-denied', 'This is not your order.');
    if (!EDITABLE_STATUSES.has(String(order.status ?? '').toLowerCase())) {
      throw new HttpsError('failed-precondition', 'The price can no longer change for this order.');
    }
    const originalSubtotal = Number(order.originalSubtotal ?? order.subtotal ?? 0);
    const originalDeliveryFee = Number(order.originalDeliveryFee ?? order.deliveryFee ?? 0);
    const originalTotal = Number(order.originalTotal ?? order.total ?? 0);
    // The delivery fee is set by Snako from the road distance: the store
    // may lower the food price only.
    if (order.deliveryPricing?.auto === true && Math.abs(deliveryFee - Number(order.deliveryFee ?? 0)) > 0.5) {
      throw new HttpsError('failed-precondition', 'The delivery fee is set automatically and cannot be changed.');
    }
    if (subtotal > originalSubtotal || deliveryFee > originalDeliveryFee) {
      throw new HttpsError('invalid-argument', 'A special price can only be lower than the original price.');
    }
    const oldSubtotal = Number(order.subtotal ?? 0);
    const taxRate = oldSubtotal > 0 ? Number(order.tax ?? 0) / oldSubtotal : 0;
    const tax = Math.round(subtotal * taxRate * 100) / 100;
    const total = Math.round((subtotal + deliveryFee + tax) * 100) / 100;
    transaction.update(orderRef, {
      originalSubtotal,
      originalDeliveryFee,
      originalTotal,
      subtotal,
      deliveryFee,
      tax,
      total,
      specialPrice: {note: note || null, at: FieldValue.serverTimestamp()},
      updatedAt: FieldValue.serverTimestamp(),
    });
    return {order, total, originalTotal};
  });
  const store = String(result.order.restaurantName ?? 'المحل');
  const message = `${store} منحك سعرا خاصا لطلبك #${orderId.slice(0, 8)}: ` +
    `المجموع الجديد ${Math.round(result.total)} دج بدل ${Math.round(result.originalTotal)} دج.` +
    (note ? ` ${note}` : '');
  await db().collection('notifications').add({
    userId: result.order.customerId,
    title: '🎁 سعر خاص لطلبك',
    message,
    body: message,
    type: 'order_update',
    orderId,
    read: false,
    isRead: false,
    createdAt: FieldValue.serverTimestamp(),
  });
  return {total: result.total, originalTotal: result.originalTotal};
});

const offerText = (offer: FirebaseFirestore.DocumentData) => {
  const value = Number(offer.value ?? 0);
  const off = offer.discountType === 'percent' ? `-${value}%` : `-${Math.round(value)} دج`;
  const min = Number(offer.minOrder ?? 0) > 0 ? ` (ابتداء من ${Math.round(Number(offer.minOrder))} دج)` : '';
  return `${off}${min}`;
};

/** Tells customers about an offer that has started (once per offer). */
async function announceOffer(offerRef: FirebaseFirestore.DocumentReference) {
  const claimed = await db().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(offerRef);
    const offer = snapshot.data();
    if (!offer || offer.active === false || offer.announcedAt) return null;
    const now = Date.now();
    const starts = (offer.startsAt as Timestamp | undefined)?.toMillis() ?? 0;
    const ends = (offer.endsAt as Timestamp | undefined)?.toMillis() ?? Infinity;
    if (starts > now || ends <= now) return null;
    transaction.update(offerRef, {announcedAt: FieldValue.serverTimestamp()});
    return offer;
  });
  if (!claimed) return 0;
  const customers = await db().collection('users').where('userType', '==', 'customer').get();
  const cutoff = Date.now() - 20 * 3600 * 1000;
  const recipients = customers.docs.filter((doc) => {
    const u = doc.data();
    const last = (u.lastOfferNotifiedAt as Timestamp | undefined)?.toMillis() ?? 0;
    return u.isActive !== false && u.banned !== true && !u.deletionDate && last < cutoff;
  });
  const store = String(claimed.restaurantName ?? 'محل في سناكو');
  const title = `🔥 عرض جديد عند ${store}`.slice(0, 120);
  const message = `${String(claimed.title ?? 'تخفيض')} ${offerText(claimed)}. اطلب الآن من سناكو!`.slice(0, 500);
  for (let i = 0; i < recipients.length; i += 200) {
    const batch = db().batch();
    for (const doc of recipients.slice(i, i + 200)) {
      batch.set(db().collection('notifications').doc(), {
        userId: doc.id,
        title,
        message,
        body: message,
        type: 'offer',
        target: 'restaurant',
        restaurantId: claimed.restaurantId,
        offerId: offerRef.id,
        read: false,
        isRead: false,
        createdAt: FieldValue.serverTimestamp(),
      });
      batch.update(doc.ref, {lastOfferNotifiedAt: FieldValue.serverTimestamp()});
    }
    await batch.commit();
  }
  logger.info('Offer announced', {offerId: offerRef.id, recipients: recipients.length});
  return recipients.length;
}

export const announceNewOffer = onDocumentCreated(
  {document: 'offers/{offerId}', region: REGION},
  async (event) => {
    if (event.data) await announceOffer(event.data.ref);
  },
);

/** Offers scheduled for later are announced when they start. */
export const announceStartedOffers = onSchedule(
  {schedule: 'every 15 minutes', timeZone: 'Africa/Algiers', region: REGION},
  async () => {
    const now = Timestamp.now();
    const due = await db().collection('offers')
      .where('startsAt', '<=', now)
      .where('startsAt', '>=', Timestamp.fromMillis(now.toMillis() - DAY))
      .get();
    for (const doc of due.docs) {
      if (!doc.get('announcedAt') && doc.get('active') !== false) await announceOffer(doc.ref);
    }
  },
);
