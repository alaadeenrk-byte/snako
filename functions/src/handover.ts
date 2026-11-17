import {createHash, randomBytes, randomInt} from 'crypto';
import {
  DocumentReference,
  FieldValue,
  getFirestore,
} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {
  onDocumentCreated,
  onDocumentWritten,
} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall, onRequest} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';
import {escapeHtml} from './public_share_page';
import {driverWantsToWork, shouldBeOpen} from './opening_hours';

// Proof of handover. Every Snako order has two secret six-digit codes: the
// store shows the pickup code and the customer shows the delivery code; the
// driver scans (or types) them, so a driver cannot mark an order picked up or
// delivered on their own. Deliveries outside Snako ("driver jobs") work the
// other way round: the driver shows a QR code, the store or customer scans it
// with any phone camera, confirms on a web page and is invited to Snako.

const REGION = 'europe-west1';
const CUSTOMER_HOST = 'https://food-delivery-mvp-2026-customer.web.app';
const RESTAURANT_HOST = 'https://food-delivery-mvp-2026-restaurant.web.app';
const DRIVER_HOST = 'https://food-delivery-mvp-2026-driver.web.app';

const ACTIVE_STATUSES = ['confirmed', 'preparing', 'ready', 'pickedUp'];
const PICKUP_FROM = ['confirmed', 'preparing', 'ready'];
const MAX_CODE_ATTEMPTS = 5;
const TAX_RATE = 0.08;
const MAX_DELIVERY_FEE = 5000;
const MAX_ORDERS_PER_10_MIN = 5;
const MAX_DRIVER_JOBS_PER_DAY = 60;

type Stage = 'pickup' | 'delivery';

const db = () => getFirestore();

function stageOf(value: unknown): Stage {
  if (value === 'pickup' || value === 'delivery') return value;
  throw new HttpsError('invalid-argument', 'Stage must be pickup or delivery.');
}

function sixDigitCode(): string {
  return randomInt(0, 1_000_000).toString().padStart(6, '0');
}

function orderQrUrl(orderId: string, stage: Stage, code: string): string {
  const query = new URLSearchParams({o: orderId, s: stage, c: code});
  return `${CUSTOMER_HOST}/handover?${query}`;
}

function jobQrUrl(jobId: string, stage: Stage, token: string): string {
  const query = new URLSearchParams({j: jobId, s: stage, t: token});
  return `${CUSTOMER_HOST}/handover?${query}`;
}

async function notifyAdmin(type: string, message: string, data: object) {
  await db().collection('adminNotifications').add({
    type,
    message,
    ...data,
    read: false,
    createdAt: FieldValue.serverTimestamp(),
  });
}

async function requireApproved(uid: string, userType: string) {
  const user = await db().collection('users').doc(uid).get();
  if (user.get('userType') !== userType || user.get('isApproved') !== true) {
    throw new HttpsError('permission-denied', 'Your account is not approved.');
  }
  return user;
}

// ─── New orders: price check, rate limit, handover codes ───────────────────

function near(a: number, b: number, tolerance: number) {
  return Math.abs(a - b) <= tolerance;
}

/** Problems with an order's prices; empty when it matches the menu. */
async function priceProblems(order: FirebaseFirestore.DocumentData) {
  const problems: string[] = [];
  const items = Array.isArray(order.items) ? order.items : [];
  if (items.length === 0 || items.length > 50) {
    problems.push('The order has no items or too many items.');
    return problems;
  }

  let expectedSubtotal = 0;
  const menuRefs = items.map((item: {menuItemId?: unknown}) =>
    db().collection('menuItems').doc(String(item.menuItemId ?? '-')),
  );
  const menuSnapshots = await db().getAll(...menuRefs);
  items.forEach((item: Record<string, unknown>, index: number) => {
    const menu = menuSnapshots[index];
    const quantity = Number(item.quantity);
    const price = Number(item.price);
    if (!Number.isInteger(quantity) || quantity < 1 || quantity > 50) {
      problems.push(`Invalid quantity for ${String(item.name ?? 'an item')}.`);
      return;
    }
    if (!menu.exists || menu.get('restaurantId') !== order.restaurantId) {
      problems.push(`${String(item.name ?? 'An item')} is not on this menu.`);
      return;
    }
    if (!near(price, Number(menu.get('price')), 0.5)) {
      problems.push(
        `${String(item.name ?? 'An item')} costs ${menu.get('price')} DZD, ` +
          `not ${price} DZD.`,
      );
    }
    expectedSubtotal += Number(menu.get('price')) * quantity;
  });

  const subtotal = Number(order.subtotal);
  const fee = Number(order.deliveryFee);
  const tax = Number(order.tax);
  const total = Number(order.total);
  if (!near(subtotal, expectedSubtotal, 1)) {
    problems.push(`Subtotal ${subtotal} should be ${expectedSubtotal}.`);
  }
  if (!(fee >= 0 && fee <= MAX_DELIVERY_FEE)) {
    problems.push(`Delivery fee ${fee} is out of range.`);
  }
  if (!(tax >= 0 && tax <= expectedSubtotal * TAX_RATE + 2)) {
    problems.push(`Tax ${tax} is out of range.`);
  }
  // A store offer may take an amount off the food price: it must not be
  // more than the store's best running offer gives for this order.
  const discount = Number(order.discount ?? 0);
  if (!(discount >= 0)) {
    problems.push(`Discount ${discount} is not valid.`);
  } else if (discount > 0) {
    const allowed = await bestOfferDiscount(String(order.restaurantId), expectedSubtotal);
    if (discount > allowed + 1) {
      problems.push(`Discount ${discount} is more than the store's offer (${allowed}).`);
    }
  }
  if (!near(total, subtotal - Math.max(0, discount) + fee + tax, 1)) {
    problems.push(`Total ${total} does not add up.`);
  }
  return problems;
}

/** The most a running offer of this store takes off a food price. */
async function bestOfferDiscount(restaurantId: string, subtotal: number) {
  const offers = await db().collection('offers').where('restaurantId', '==', restaurantId).get();
  // Offers that ended in the last 10 minutes still count (order in progress).
  const now = Date.now();
  let best = 0;
  for (const doc of offers.docs) {
    const offer = doc.data();
    const starts = offer.startsAt?.toMillis?.() ?? 0;
    const ends = offer.endsAt?.toMillis?.() ?? Infinity;
    if (offer.active === false || starts > now || ends + 10 * 60 * 1000 <= now) continue;
    if (subtotal < Number(offer.minOrder ?? 0)) continue;
    const value = Number(offer.value ?? 0);
    const off = offer.discountType === 'percent' ? (subtotal * value) / 100 : value;
    best = Math.max(best, Math.min(off, subtotal));
  }
  return best;
}

/** Counts the customer's orders in a rolling ten-minute window. */
async function tooManyOrders(customerId: string): Promise<boolean> {
  const ref = db().collection('orderRateLimits').doc(customerId);
  return db().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    const now = Date.now();
    const windowStart = Number(snapshot.get('windowStart') ?? 0);
    const count = Number(snapshot.get('count') ?? 0);
    if (now - windowStart > 10 * 60 * 1000) {
      transaction.set(ref, {windowStart: now, count: 1});
      return false;
    }
    transaction.set(ref, {windowStart, count: count + 1});
    return count + 1 > MAX_ORDERS_PER_10_MIN;
  });
}

function handoverRef(orderId: string, stage: Stage): DocumentReference {
  return db().collection('orders').doc(orderId).collection('handover').doc(stage);
}

export const checkNewOrder = onDocumentCreated(
  {document: 'orders/{orderId}', region: REGION},
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;
    const order = snapshot.data();
    const orderId = event.params.orderId;

    // A store closed by its schedule or by an emergency takes no orders.
    const store = await db()
      .collection('restaurants')
      .doc(String(order.restaurantId))
      .get();
    if (!store.exists || !shouldBeOpen(store.data() ?? {}, new Date())) {
      await snapshot.ref.update({
        status: 'cancelled',
        cancelledBy: 'system',
        cancellationReason:
          'This store is closed right now. Please order again when it opens.',
        updatedAt: FieldValue.serverTimestamp(),
      });
      logger.info('Order cancelled: store closed', {orderId});
      return;
    }

    const problems = await priceProblems(order);
    if (await tooManyOrders(String(order.customerId))) {
      problems.push('Too many orders in ten minutes.');
    }

    if (problems.length > 0) {
      await snapshot.ref.update({
        status: 'cancelled',
        cancelledBy: 'system',
        cancellationReason:
          'This order was stopped by our safety checks. Please order again ' +
          'from the app.',
        fraudFlags: problems,
        updatedAt: FieldValue.serverTimestamp(),
      });
      await notifyAdmin(
        'order_rejected',
        `Order ${orderId} was cancelled automatically: ${problems.join(' ')}`,
        {orderId, customerId: order.customerId, problems},
      );
      logger.warn('Order rejected by safety checks', {orderId, problems});
      return;
    }

    const batch = db().batch();
    batch.set(handoverRef(orderId, 'pickup'), {
      code: sixDigitCode(),
      restaurantId: order.restaurantId,
      failedAttempts: 0,
      createdAt: FieldValue.serverTimestamp(),
    });
    batch.set(handoverRef(orderId, 'delivery'), {
      code: sixDigitCode(),
      customerId: order.customerId,
      failedAttempts: 0,
      createdAt: FieldValue.serverTimestamp(),
    });
    await batch.commit();
  },
);

// ─── Codes for the store and the customer ──────────────────────────────────

/** Returns the pickup code to the store or the delivery code to the customer. */
export const getHandoverCode = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '');
  const stage = stageOf(request.data?.stage);
  if (!orderId) throw new HttpsError('invalid-argument', 'Missing order.');

  const order = await db().collection('orders').doc(orderId).get();
  if (!order.exists) throw new HttpsError('not-found', 'Order not found.');
  const owner =
    stage === 'pickup' ? order.get('restaurantId') : order.get('customerId');
  if (owner !== uid) {
    throw new HttpsError('permission-denied', 'This code is not yours.');
  }

  const ref = handoverRef(orderId, stage);
  const code = await db().runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (snapshot.exists) return String(snapshot.get('code'));
    // Orders placed before codes existed get one on first request.
    const fresh = sixDigitCode();
    transaction.set(ref, {
      code: fresh,
      [stage === 'pickup' ? 'restaurantId' : 'customerId']: uid,
      failedAttempts: 0,
      createdAt: FieldValue.serverTimestamp(),
    });
    return fresh;
  });
  return {code, qrUrl: orderQrUrl(orderId, stage, code)};
});

// ─── Confirming a handover ─────────────────────────────────────────────────

/**
 * Confirms pickup or delivery of a Snako order.
 * - The driver sends the code they scanned or typed.
 * - The store may confirm pickup and the customer may confirm delivery
 *   themselves, without a code.
 * - A driver who cannot get the code may confirm with withoutCode and a
 *   reason; the order is flagged for review.
 */
export const confirmOrderHandover = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '');
  const stage = stageOf(request.data?.stage);
  const code = String(request.data?.code ?? '').replace(/\D/g, '');
  const withoutCode = request.data?.withoutCode === true;
  const reason = String(request.data?.reason ?? '').slice(0, 300);
  if (!orderId) throw new HttpsError('invalid-argument', 'Missing order.');

  const orderRef = db().collection('orders').doc(orderId);
  const order = await orderRef.get();
  if (!order.exists) throw new HttpsError('not-found', 'Order not found.');

  const driverId = order.get('driverId') as string | undefined;
  const status = String(order.get('status'));
  let confirmedBy: 'driver' | 'restaurant' | 'customer';
  if (uid === driverId) {
    await requireApproved(uid, 'driver');
    confirmedBy = 'driver';
  } else if (stage === 'pickup' && uid === order.get('restaurantId')) {
    confirmedBy = 'restaurant';
  } else if (stage === 'delivery' && uid === order.get('customerId')) {
    confirmedBy = 'customer';
  } else {
    throw new HttpsError('permission-denied', 'You are not on this order.');
  }
  if (!driverId) {
    throw new HttpsError('failed-precondition', 'No driver has this order yet.');
  }

  if (stage === 'pickup' && !PICKUP_FROM.includes(status)) {
    throw new HttpsError(
      'failed-precondition',
      status === 'pickedUp' ? 'Already picked up.' : `Order is ${status}.`,
    );
  }
  if (stage === 'delivery' && status !== 'pickedUp') {
    throw new HttpsError(
      'failed-precondition',
      status === 'delivered'
        ? 'Already delivered.'
        : 'The order must be picked up first.',
    );
  }

  let verified = confirmedBy !== 'driver';
  let method = `${confirmedBy}_confirmed`;
  if (confirmedBy === 'driver') {
    const ref = handoverRef(orderId, stage);
    const handover = await ref.get();
    const attempts = Number(handover.get('failedAttempts') ?? 0);
    if (withoutCode) {
      if (reason.trim().length < 5) {
        throw new HttpsError(
          'invalid-argument',
          'Explain why you have no code.',
        );
      }
      method = 'driver_without_code';
    } else {
      if (attempts >= MAX_CODE_ATTEMPTS) {
        throw new HttpsError(
          'resource-exhausted',
          'Too many wrong codes. Ask the other person to confirm in their app.',
        );
      }
      if (!handover.exists || code.length !== 6 || code !== handover.get('code')) {
        await ref.set(
          {failedAttempts: FieldValue.increment(1)},
          {merge: true},
        );
        if (attempts + 1 >= MAX_CODE_ATTEMPTS) {
          await notifyAdmin(
            'handover_code_locked',
            `Driver ${uid} entered ${MAX_CODE_ATTEMPTS} wrong ${stage} codes ` +
              `for order ${orderId}.`,
            {orderId, driverId: uid, stage},
          );
        }
        throw new HttpsError('permission-denied', 'Wrong code.');
      }
      verified = true;
      method = 'driver_scanned_code';
    }
  }

  const record = {
    verified,
    method,
    confirmedBy: uid,
    reason: withoutCode ? reason : null,
    at: FieldValue.serverTimestamp(),
  };
  if (stage === 'pickup') {
    await orderRef.update({
      'status': 'pickedUp',
      'pickedUpAt': FieldValue.serverTimestamp(),
      'handover.pickup': record,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': confirmedBy,
    });
  } else {
    const isCash = order.get('paymentMethod') === 'cash';
    await orderRef.update({
      'status': 'delivered',
      ...(isCash ? {paymentStatus: 'paid'} : {}),
      'actualDeliveryTime': FieldValue.serverTimestamp(),
      'handover.delivery': record,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': confirmedBy,
    });
    // After the delivery the driver follows their work mode again: a driver
    // who switched off, or whose shift ended, goes offline.
    const driverDoc = await db().collection('drivers').doc(driverId).get();
    const nextStatus = driverWantsToWork(driverDoc.data() ?? {}, new Date())
      ? 'available'
      : 'offline';
    await db().collection('drivers').doc(driverId).set(
      {
        status: nextStatus,
        totalDeliveries: FieldValue.increment(1),
        updatedAt: FieldValue.serverTimestamp(),
      },
      {merge: true},
    );
  }

  if (!verified) {
    await notifyAdmin(
      'handover_without_code',
      `Driver ${uid} confirmed ${stage} of order ${orderId} without a code: ` +
        reason,
      {orderId, driverId: uid, stage, reason},
    );
  }
  return {status: stage === 'pickup' ? 'pickedUp' : 'delivered', verified};
});

// ─── Live tracking access ──────────────────────────────────────────────────

/**
 * Lets the customer and the store of an active order read its driver's live
 * location; access ends when the order is delivered or cancelled.
 */
export const syncTrackingWatchers = onDocumentWritten(
  {document: 'orders/{orderId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    const activeDriver = (order?: FirebaseFirestore.DocumentData) =>
      order?.driverId && ACTIVE_STATUSES.includes(String(order.status))
        ? String(order.driverId)
        : null;
    const watchers = (order: FirebaseFirestore.DocumentData) =>
      [order.customerId, order.restaurantId].filter(Boolean);

    const was = activeDriver(before);
    const now = activeDriver(after);
    if (was && was !== now && before) {
      await db()
        .collection('driver_locations')
        .doc(was)
        .set(
          {watcherIds: FieldValue.arrayRemove(...watchers(before))},
          {merge: true},
        );
    }
    if (now && now !== was && after) {
      await db()
        .collection('driver_locations')
        .doc(now)
        .set(
          {watcherIds: FieldValue.arrayUnion(...watchers(after))},
          {merge: true},
        );
    }
  },
);

// ─── Deliveries outside Snako ──────────────────────────────────────────────

/** A driver records a delivery for a store or customer not on Snako. */
export const createDriverJob = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const user = await requireApproved(uid, 'driver');

  const clean = (value: unknown, max: number) =>
    String(value ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
  const storeName = clean(request.data?.storeName, 80);
  const customerName = clean(request.data?.customerName, 80);
  const note = clean(request.data?.note, 300);
  if (storeName.length < 2) {
    throw new HttpsError('invalid-argument', 'Enter the store name.');
  }

  const day = new Date().toISOString().slice(0, 10);
  const counterRef = db().collection('driverJobCounters').doc(`${uid}_${day}`);
  await db().runTransaction(async (transaction) => {
    const counter = await transaction.get(counterRef);
    const count = Number(counter.get('count') ?? 0);
    if (count >= MAX_DRIVER_JOBS_PER_DAY) {
      throw new HttpsError(
        'resource-exhausted',
        'Daily limit reached for outside deliveries.',
      );
    }
    transaction.set(counterRef, {count: count + 1, driverId: uid, day});
  });

  const jobRef = db().collection('driverJobs').doc();
  const pickupToken = randomBytes(12).toString('hex');
  const deliveryToken = randomBytes(12).toString('hex');
  await jobRef.set({
    driverId: uid,
    driverName: String(user.get('name') ?? ''),
    storeName,
    customerName,
    note,
    status: 'created',
    pickupToken,
    deliveryToken,
    pickupUrl: jobQrUrl(jobRef.id, 'pickup', pickupToken),
    deliveryUrl: jobQrUrl(jobRef.id, 'delivery', deliveryToken),
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {jobId: jobRef.id};
});

// ─── Web page opened by scanning a QR code ─────────────────────────────────

function page(title: string, body: string): string {
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>${escapeHtml(title)} | Snako</title>
<meta name="theme-color" content="#D9341C">
<style>
*{box-sizing:border-box}body{margin:0;background:#f8f6f1;color:#291c18;font:16px/1.5 system-ui,sans-serif}
main{max-width:520px;margin:auto;padding:24px 20px}header{font-weight:800;color:#d9341c;font-size:1.4rem}
h1{font-size:1.6rem;line-height:1.2;margin:18px 0 8px}p{color:#5d514c}
.card{background:#fff;border-radius:16px;padding:16px 18px;margin:16px 0;box-shadow:0 1px 3px rgba(0,0,0,.08)}
.button{display:block;width:100%;margin:10px 0;padding:14px 18px;border:0;border-radius:12px;background:#d9341c;color:#fff;text-align:center;text-decoration:none;font-weight:700;font-size:1rem;cursor:pointer}
.secondary{background:#1e1a1d}.ok{color:#1d8a6f;font-weight:700}.ar{direction:rtl;text-align:right}
</style>
</head>
<body><main><header>snako · سناكو</header>${body}</main></body>
</html>`;
}

function hashIp(ip: string | undefined): string {
  return createHash('sha256').update(String(ip ?? '')).digest('hex').slice(0, 16);
}

export const handoverPage = onRequest({region: REGION}, async (request, response) => {
  const query = request.query;
  const text = (value: unknown) => (typeof value === 'string' ? value : '');
  response.set('Cache-Control', 'no-store');

  // A Snako order code: meant for the driver's in-app scanner.
  if (text(query.o)) {
    response.send(
      page(
        'Snako handover code',
        '<h1>Show this code to your Snako driver</h1>' +
          '<p>Your driver scans it in the Snako Driver app to confirm the ' +
          'handover. Do not share it with anyone else.</p>' +
          '<p class="ar">أظهر هذا الرمز لسائق سناكو فقط ليؤكد الاستلام.</p>' +
          `<a class="button" href="${CUSTOMER_HOST}">Open Snako</a>`,
      ),
    );
    return;
  }

  const jobId = text(query.j);
  const token = text(query.t);
  let stage: Stage;
  try {
    stage = stageOf(text(query.s));
  } catch {
    response.status(400).send(page('Invalid code', '<h1>This code is not valid.</h1>'));
    return;
  }
  if (!/^[A-Za-z0-9]{10,40}$/.test(jobId) || !/^[a-f0-9]{24}$/.test(token)) {
    response.status(400).send(page('Invalid code', '<h1>This code is not valid.</h1>'));
    return;
  }

  const jobRef = db().collection('driverJobs').doc(jobId);
  const job = await jobRef.get();
  if (!job.exists || job.get(`${stage}Token`) !== token) {
    response.status(404).send(page('Invalid code', '<h1>This code is not valid.</h1>'));
    return;
  }

  const driverId = String(job.get('driverId'));
  // Referral links only for an active affiliate (only those referrals count).
  const member = await db().collection('affiliateMembers').doc(driverId).get();
  const isAffiliate = member.exists && member.get('status') === 'active';
  const partnerLink = isAffiliate
    ? `${RESTAURANT_HOST}/register?ref=${encodeURIComponent(driverId)}`
    : `${RESTAURANT_HOST}/register`;
  const driverLink = isAffiliate
    ? `${DRIVER_HOST}/register?ref=${encodeURIComponent(driverId)}`
    : `${DRIVER_HOST}/register`;
  const customerLink = `${CUSTOMER_HOST}/register`;

  let justConfirmed = false;
  if (request.method === 'POST') {
    justConfirmed = await db().runTransaction(async (transaction) => {
      const fresh = await transaction.get(jobRef);
      if (fresh.get(`${stage}.confirmedAt`)) return false;
      if (stage === 'delivery' && !fresh.get('pickup.confirmedAt')) {
        // Delivery without a recorded pickup is still accepted, and noted.
        transaction.update(jobRef, {'flags': FieldValue.arrayUnion('delivery_before_pickup')});
      }
      transaction.update(jobRef, {
        [`${stage}.confirmedAt`]: FieldValue.serverTimestamp(),
        [`${stage}.ipHash`]: hashIp(request.ip),
        [`${stage}.userAgent`]: String(request.get('user-agent') ?? '').slice(0, 200),
        'status': stage === 'pickup' ? 'pickedUp' : 'delivered',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return true;
    });
  }

  const confirmed = justConfirmed || Boolean(job.get(`${stage}.confirmedAt`));
  const driverName = escapeHtml(String(job.get('driverName') || 'your driver'));
  const storeName = escapeHtml(String(job.get('storeName') ?? ''));
  const heading =
    stage === 'pickup'
      ? `Hand the order to ${driverName}`
      : `Your order from ${storeName} is here`;
  const question =
    stage === 'pickup'
      ? 'Tap to confirm you handed this order to the driver.'
      : 'Tap to confirm you received your order.';
  const questionAr =
    stage === 'pickup'
      ? 'اضغط لتأكيد تسليم الطلب للسائق.'
      : 'اضغط لتأكيد استلام طلبك.';

  const action = `/handover?j=${encodeURIComponent(jobId)}&s=${stage}&t=${token}`;
  const confirmBlock = confirmed
    ? '<p class="ok">✓ Confirmed. Thank you! · تم التأكيد، شكرا!</p>'
    : `<form method="post" action="${escapeHtml(action)}">` +
      `<p>${question}</p><p class="ar">${questionAr}</p>` +
      '<button class="button" type="submit">Confirm · تأكيد</button></form>';

  const invite =
    stage === 'pickup'
      ? '<h2>Get more orders with Snako</h2>' +
        '<p>Put your menu on Snako and receive orders from customers near you.</p>' +
        `<a class="button" href="${escapeHtml(partnerLink)}">Join Snako as a store</a>` +
        `<a class="button secondary" href="${escapeHtml(driverLink)}">Deliver with Snako</a>`
      : '<h2>Order again with Snako</h2>' +
        '<p>Order from stores near you and follow your driver live on the map.</p>' +
        `<a class="button" href="${escapeHtml(customerLink)}">Get the Snako app</a>` +
        `<a class="button secondary" href="${escapeHtml(partnerLink)}">Own a store? Join Snako</a>`;

  response.send(
    page(
      'Confirm handover',
      `<h1>${heading}</h1>` +
        `<div class="card"><p><b>Store:</b> ${storeName}</p>` +
        `<p><b>Driver:</b> ${driverName}</p></div>` +
        `<div class="card">${confirmBlock}</div>` +
        `<div class="card">${invite}</div>`,
    ),
  );
});

// ─── Opening hours ──────────────────────────────────────────────────────────

/**
 * Every 5 minutes, opens and closes stores by their weekly schedule and keeps
 * emergency-closed stores closed. Stores without a schedule keep their
 * manual switch.
 */
export const applyOpeningHours = onSchedule(
  {schedule: 'every 5 minutes', timeZone: 'Africa/Algiers', region: REGION},
  async () => {
    const [scheduled, emergency] = await Promise.all([
      db().collection('restaurants').where('scheduleEnabled', '==', true).get(),
      db().collection('restaurants').where('emergencyClosed', '==', true).get(),
    ]);
    const now = new Date();
    const seen = new Set<string>();
    const batch = db().batch();
    let changes = 0;
    for (const doc of [...scheduled.docs, ...emergency.docs]) {
      if (seen.has(doc.id)) continue;
      seen.add(doc.id);
      const open = shouldBeOpen(doc.data(), now);
      if (doc.get('isOpen') !== open) {
        batch.update(doc.ref, {
          isOpen: open,
          openStateChangedBy: 'schedule',
          openStateChangedAt: FieldValue.serverTimestamp(),
        });
        changes++;
      }
    }
    if (changes > 0) await batch.commit();
    logger.info('Applied opening hours', {stores: seen.size, changes});
  },
);

/**
 * Every 5 minutes, puts drivers online or offline by their work mode while
 * their app is closed: scheduled drivers by their work hours (or a manual
 * choice until the next shift change), and manual drivers who switched off
 * stay off even if a finished job set them available. Drivers on a job keep
 * their status.
 */
export const applyDriverWorkHours = onSchedule(
  {schedule: 'every 5 minutes', timeZone: 'Africa/Algiers', region: REGION},
  async () => {
    const [scheduled, switchedOff] = await Promise.all([
      db().collection('drivers').where('availabilityMode', '==', 'scheduled').get(),
      db().collection('drivers').where('manualOffline', '==', true).get(),
    ]);
    const now = new Date();
    const seen = new Set<string>();
    const batch = db().batch();
    let changes = 0;
    for (const doc of [...scheduled.docs, ...switchedOff.docs]) {
      if (seen.has(doc.id)) continue;
      seen.add(doc.id);
      const status = doc.get('status');
      if (status !== 'available' && status !== 'offline') continue;
      const wanted = driverWantsToWork(doc.data(), now) ? 'available' : 'offline';
      if (status !== wanted) {
        batch.update(doc.ref, {
          status: wanted,
          statusChangedBy: 'workHours',
          updatedAt: FieldValue.serverTimestamp(),
        });
        changes++;
      }
    }
    if (changes > 0) await batch.commit();
    logger.info('Applied driver work hours', {drivers: seen.size, changes});
  },
);
