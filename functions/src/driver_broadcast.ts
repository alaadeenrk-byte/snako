import {FieldValue, getFirestore, Timestamp} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

import {DriverCandidate, pickNearbyDrivers} from './driver_broadcast_policy';

// A store without a favourite driver sends an order to all nearby drivers;
// the first driver to accept takes it (the drivers' claim is a transaction,
// so only one can win).

const REGION = 'europe-west1';
// Looked up on use: the app is initialised in index.ts after imports load.
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});
const OPEN_STATUSES = ['pending', 'confirmed', 'preparing', 'ready'];

function point(value: unknown): {lat: number; lng: number} | undefined {
  if (!value || typeof value !== 'object') return undefined;
  const v = value as Record<string, unknown>;
  const lat = Number(v.latitude ?? v.lat ?? v._latitude);
  const lng = Number(v.longitude ?? v.lng ?? v._longitude);
  return Number.isFinite(lat) && Number.isFinite(lng) ? {lat, lng} : undefined;
}

/** Partner app: send one order to every available driver near the store. */
export const broadcastOrderToDrivers = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const orderId = String(request.data?.orderId ?? '').trim();
  if (!orderId) throw new HttpsError('invalid-argument', 'Choose an order.');

  const orderRef = db.collection('orders').doc(orderId);
  const order = await orderRef.get();
  if (!order.exists) throw new HttpsError('not-found', 'This order no longer exists.');
  if (order.get('restaurantId') !== uid) {
    throw new HttpsError('permission-denied', 'This order belongs to another store.');
  }
  if (order.get('driverId')) {
    throw new HttpsError('failed-precondition', 'A driver already has this order.');
  }
  // A multi-store cart has one driver, sent from the first store's order.
  if (order.get('deliveryGroupId') && order.get('deliveryLead') === false) {
    throw new HttpsError('failed-precondition',
      'This order is part of a multi-store delivery: the driver of the first store picks it up.');
  }
  const status = String(order.get('status') ?? '').toLowerCase();
  if (!OPEN_STATUSES.includes(status)) {
    throw new HttpsError('failed-precondition', 'This order can no longer be delivered.');
  }

  const store = await db.collection('restaurants').doc(uid).get();
  const storePoint = point(store.get('location'));
  if (!storePoint) {
    throw new HttpsError('failed-precondition', 'Set your store location first (Profile > Store location).');
  }

  // Same rule as the "Assign driver" list: active, available, sharing location.
  const driverDocs = await db.collection('drivers')
    .where('isActive', '==', true)
    .where('status', '==', 'available')
    .where('isLocationSharingEnabled', '==', true)
    .get();
  const ids = driverDocs.docs.map((doc) => doc.id);
  const [liveDocs, userDocs] = ids.length === 0 ? [[], []] : await Promise.all([
    db.getAll(...ids.map((id) => db.collection('driver_locations').doc(id))),
    db.getAll(...ids.map((id) => db.collection('users').doc(id))),
  ]);
  const candidates: DriverCandidate[] = [];
  driverDocs.docs.forEach((doc, index) => {
    const user = userDocs[index];
    // Only approved, unblocked driver accounts hear about orders.
    if (!user?.exists || user.get('isApproved') !== true || user.get('banned') === true ||
        user.get('userType') !== 'driver') return;
    const live = liveDocs[index];
    const livePoint = live?.exists ? point(live.data()) : undefined;
    const at = live?.exists ? live.get('timestamp') : undefined;
    candidates.push({
      id: doc.id,
      live: livePoint && at instanceof Timestamp ? {...livePoint, atMillis: at.toMillis()} : undefined,
      saved: point(doc.get('currentLocation')),
    });
  });
  const picked = pickNearbyDrivers(storePoint, candidates, Date.now());

  // Open the order to everyone; a store that had offered it to one driver
  // takes that offer back.
  const sent = await db.runTransaction(async (tx) => {
    const fresh = await tx.get(orderRef);
    if (fresh.get('driverId')) return false;
    const freshStatus = String(fresh.get('status') ?? '').toLowerCase();
    if (!OPEN_STATUSES.includes(freshStatus)) return false;
    tx.update(orderRef, {
      pendingDriverId: FieldValue.delete(),
      ...(freshStatus === 'pending' ? {status: 'confirmed', 'statusTimes.confirmed': FieldValue.serverTimestamp()} : {}),
      driverBroadcast: {
        at: FieldValue.serverTimestamp(),
        radiusKm: picked.radiusKm,
        driverCount: picked.drivers.length,
      },
      updatedAt: FieldValue.serverTimestamp(),
      updatedBy: 'restaurant',
    });
    return true;
  });
  if (!sent) throw new HttpsError('failed-precondition', 'A driver already has this order.');

  const storeName = String(store.get('name') ?? order.get('restaurantName') ?? 'A store');
  const message = `${storeName}: order #${orderId.slice(0, 8)} is open to drivers nearby. The first to accept takes it.`;
  const batch = db.batch();
  for (const driver of picked.drivers) {
    batch.set(db.collection('notifications').doc(), {
      userId: driver.id,
      title: 'New order near you',
      message,
      body: message,
      type: 'order_update',
      orderId,
      read: false,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });
  }
  if (picked.drivers.length > 0) await batch.commit();
  logger.info('Order sent to nearby drivers', {
    orderId, restaurantId: uid, radiusKm: picked.radiusKm, drivers: picked.drivers.length,
  });
  return {drivers: picked.drivers.length, radiusKm: picked.radiusKm};
});
