import {FieldValue, Timestamp, getFirestore} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {onDocumentUpdated} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';
import {requireAdmin} from './guest_reminders';

// Admin panel back end: deleting an account at once, recording order events
// (status times, driver declines) and the dashboard's user and order
// analytics, plus bug reports and feedback sent from the apps.

const REGION = 'europe-west1';
const db = () => getFirestore();
// Algeria is UTC+1 all year (no daylight saving).
const ALGERIA_OFFSET_MS = 60 * 60 * 1000;
const HOUR = 3600 * 1000;
const DAY = 24 * HOUR;

/** Removes an account and everything that belongs to it, now. */
export async function purgeAccount(uid: string, data: FirebaseFirestore.DocumentData) {
  if (data.userType === 'restaurant') {
    const menu = await db().collection('menuItems').where('restaurantId', '==', uid).get();
    for (let i = 0; i < menu.docs.length; i += 400) {
      const batch = db().batch();
      menu.docs.slice(i, i + 400).forEach((item) => batch.delete(item.ref));
      await batch.commit();
    }
    await db().recursiveDelete(db().collection('restaurants').doc(uid));
  }
  if (data.userType === 'driver') await db().recursiveDelete(db().collection('drivers').doc(uid));
  const notifications = await db().collection('notifications').where('userId', '==', uid).get();
  for (let i = 0; i < notifications.docs.length; i += 400) {
    const batch = db().batch();
    notifications.docs.slice(i, i + 400).forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
  }
  await db().collection('profileReminders').doc(uid).delete().catch(() => undefined);
  await db().recursiveDelete(db().collection('users').doc(uid));
  try {
    await (await import('firebase-admin/auth')).getAuth().deleteUser(uid);
  } catch (error) {
    logger.warn(`Could not remove auth account ${uid}`, error);
  }
}

/** Admin panel: delete an account immediately (no 60-day wait). */
export const deleteAccountNow = onCall({region: REGION, timeoutSeconds: 300}, async (request) => {
  await requireAdmin(request.auth);
  const uid = String(request.data?.uid ?? '').trim();
  if (!uid) throw new HttpsError('invalid-argument', 'Choose an account.');
  if (uid === request.auth?.uid) throw new HttpsError('failed-precondition', 'You cannot delete your own account here.');
  const snapshot = await db().collection('users').doc(uid).get();
  if (!snapshot.exists) throw new HttpsError('not-found', 'Account not found.');
  const data = snapshot.data()!;
  await purgeAccount(uid, data);
  await db().collection('adminLog').add({
    action: 'delete_now',
    uid,
    userType: data.userType ?? null,
    name: data.name ?? null,
    by: request.auth?.uid ?? null,
    at: FieldValue.serverTimestamp(),
  });
  return {deleted: true};
});

/** Records when a driver turns an offer down, and counts delivered dishes. */
export const trackOrderEvents = onDocumentUpdated(
  {document: 'orders/{orderId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    const updates: Record<string, unknown> = {};
    const oldStatus = String(before.status ?? '').toLowerCase();
    const newStatus = String(after.status ?? '').toLowerCase();
    // Status times are kept in statusAt (trackOrderDelivery). Writing a second
    // copy here cost one more order write, and one more round of every
    // order trigger, at each status change.
    const offeredTo = typeof before.pendingDriverId === 'string' ? before.pendingDriverId : '';
    if (offeredTo && !after.pendingDriverId && !after.driverId && newStatus !== 'cancelled') {
      updates.driverDeclineCount = FieldValue.increment(1);
      updates.declinedDriverIds = FieldValue.arrayUnion(offeredTo);
    }
    if (Object.keys(updates).length > 0) await event.data!.after.ref.update(updates);
    // Delivered: count each dish, for the customer app's "most ordered".
    if (newStatus === 'delivered' && oldStatus !== 'delivered' && Array.isArray(after.items)) {
      const batch = db().batch();
      for (const item of after.items.slice(0, 50)) {
        const id = typeof item?.menuItemId === 'string' ? item.menuItemId : '';
        const quantity = Number(item?.quantity) || 1;
        if (id) batch.set(db().collection('menuItems').doc(id), {orderCount: FieldValue.increment(quantity)}, {merge: true});
      }
      await batch.commit().catch((error) => logger.warn('Could not count ordered dishes', error));
    }
  },
);

type Range = '24h' | '7d' | '30d' | '90d' | '365d';
const RANGES: Record<Range, {ms: number; bucket: 'hour' | 'day' | 'week' | 'month'; count: number}> = {
  '24h': {ms: DAY, bucket: 'hour', count: 24},
  '7d': {ms: 7 * DAY, bucket: 'day', count: 7},
  '30d': {ms: 30 * DAY, bucket: 'day', count: 30},
  '90d': {ms: 90 * DAY, bucket: 'week', count: 13},
  '365d': {ms: 365 * DAY, bucket: 'month', count: 12},
};
const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const WEEKDAYS = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

/** Chart buckets ending now, in Algeria time. */
function buckets(range: Range, now: number) {
  const {bucket, count} = RANGES[range];
  const local = new Date(now + ALGERIA_OFFSET_MS);
  const starts: number[] = [];
  const labels: string[] = [];
  for (let i = count - 1; i >= 0; i--) {
    const d = new Date(local);
    if (bucket === 'hour') { d.setUTCMinutes(0, 0, 0); d.setUTCHours(d.getUTCHours() - i); }
    if (bucket === 'day') { d.setUTCHours(0, 0, 0, 0); d.setUTCDate(d.getUTCDate() - i); }
    if (bucket === 'week') { d.setUTCHours(0, 0, 0, 0); d.setUTCDate(d.getUTCDate() - 7 * i - 6); }
    if (bucket === 'month') { d.setUTCHours(0, 0, 0, 0); d.setUTCDate(1); d.setUTCMonth(d.getUTCMonth() - i); }
    starts.push(d.getTime() - ALGERIA_OFFSET_MS);
    labels.push(bucket === 'hour' ? `${String(d.getUTCHours()).padStart(2, '0')}:00`
      : bucket === 'month' ? `${MONTHS[d.getUTCMonth()]} ${String(d.getUTCFullYear()).slice(2)}`
        : `${d.getUTCDate()} ${MONTHS[d.getUTCMonth()]}`);
  }
  const indexOf = (millis: number) => {
    for (let i = starts.length - 1; i >= 0; i--) if (millis >= starts[i]) return millis <= now ? i : -1;
    return -1;
  };
  return {labels, indexOf};
}

const millisOf = (value: unknown) => value instanceof Timestamp ? value.toMillis()
  : typeof value === 'number' ? value : null;
const localHour = (millis: number) => new Date(millis + ALGERIA_OFFSET_MS).getUTCHours();
const localWeekday = (millis: number) => new Date(millis + ALGERIA_OFFSET_MS).getUTCDay();
const pick = <T>(counts: number[], names: T[]) => {
  const max = Math.max(...counts);
  return max > 0 ? names[counts.indexOf(max)] : null;
};

/** Admin dashboard: users and orders for the chosen period, vs the one before. */
export const getAdminAnalytics = onCall({region: REGION, timeoutSeconds: 120}, async (request) => {
  await requireAdmin(request.auth);
  const range = String(request.data?.range ?? '7d') as Range;
  if (!RANGES[range]) throw new HttpsError('invalid-argument', 'Unknown period.');
  const now = Date.now();
  const start = now - RANGES[range].ms;
  const previousStart = start - RANGES[range].ms;
  const {labels, indexOf} = buckets(range, now);
  const zeros = () => labels.map(() => 0);

  // ── Users ──
  const types = ['customer', 'driver', 'restaurant'] as const;
  const users = await db().collection('users').get();
  const userTotals: Record<string, Record<string, number>> = {};
  const newUsers: Record<string, {current: number; previous: number; series: number[]}> = {};
  for (const type of types) {
    userTotals[type] = {total: 0, active: 0, toCheck: 0, blocked: 0, deactivated: 0, pendingDeletion: 0};
    newUsers[type] = {current: 0, previous: 0, series: zeros()};
  }
  const signupHours = Array(24).fill(0);
  for (const doc of users.docs) {
    const u = doc.data();
    const type = u.userType as typeof types[number];
    if (!userTotals[type]) continue;
    const t = userTotals[type];
    t.total++;
    if (u.deletionDate) t.pendingDeletion++;
    else if (u.rejected === true) t.blocked++;
    else if (u.isActive === false || u.banned === true) t.deactivated++;
    else t.active++;
    if (u.needsReview === true && u.rejected !== true) t.toCheck++;
    const created = millisOf(u.createdAt);
    if (created === null) continue;
    if (created >= start) {
      newUsers[type].current++;
      const index = indexOf(created);
      if (index >= 0) newUsers[type].series[index]++;
      signupHours[localHour(created)]++;
    } else if (created >= previousStart) {
      newUsers[type].previous++;
    }
  }
  const driversOnline = (await db().collection('drivers').where('isAvailable', '==', true).count().get()).data().count;
  const guestDevices = (await db().collection('guestDevices').count().get()).data().count;

  // ── Orders ──
  const orders = await db().collection('orders')
    .where('createdAt', '>=', Timestamp.fromMillis(previousStart)).get();
  const blank = () => ({
    total: 0, delivered: 0, cancelled: 0, inProgress: 0, revenue: 0,
    notAcceptedByStore: 0, cancelledByStore: 0, cancelledByCustomer: 0, noDriver: 0,
    driverDeclines: 0, deliveryMinutesSum: 0, deliveryMinutesCount: 0,
  });
  const current = blank();
  const previous = blank();
  const series = {orders: zeros(), delivered: zeros(), cancelled: zeros(), revenue: zeros()};
  const orderHours = Array(24).fill(0);
  const orderWeekdays = Array(7).fill(0);
  const stores = new Map<string, {name: string; orders: number; delivered: number; cancelled: number}>();
  const drivers = new Map<string, {delivered: number; declined: number}>();
  for (const doc of orders.docs) {
    const o = doc.data();
    const created = millisOf(o.createdAt);
    if (created === null) continue;
    const isCurrent = created >= start;
    const m = isCurrent ? current : previous;
    const status = String(o.status ?? '').toLowerCase();
    const total = Number(o.total ?? 0) || 0;
    const reason = String(o.cancelReason ?? o.cancellationReason ?? '').toLowerCase();
    const by = String(o.cancelledBy ?? '').toLowerCase();
    m.total++;
    m.driverDeclines += Number(o.driverDeclineCount ?? 0) || 0;
    if (status === 'delivered') {
      m.delivered++;
      m.revenue += total;
      const deliveredAt = millisOf(o.statusAt?.delivered ?? o.statusTimes?.delivered);
      if (deliveredAt && deliveredAt > created) {
        m.deliveryMinutesSum += (deliveredAt - created) / 60000;
        m.deliveryMinutesCount++;
      }
    } else if (status === 'cancelled') {
      m.cancelled++;
      if (reason === 'restaurant_no_response') m.notAcceptedByStore++;
      else if (by === 'customer') m.cancelledByCustomer++;
      else if (by === 'restaurant' || by === 'store' || by === 'partner') m.cancelledByStore++;
      if (!o.driverId && reason !== 'restaurant_no_response' && by !== 'customer') m.noDriver++;
    } else {
      m.inProgress++;
    }
    if (!isCurrent) continue;
    const index = indexOf(created);
    if (index >= 0) {
      series.orders[index]++;
      if (status === 'delivered') { series.delivered[index]++; series.revenue[index] += total; }
      if (status === 'cancelled') series.cancelled[index]++;
    }
    orderHours[localHour(created)]++;
    orderWeekdays[localWeekday(created)]++;
    const storeId = String(o.restaurantId ?? '');
    if (storeId) {
      const s = stores.get(storeId) ?? {name: String(o.restaurantName ?? storeId.slice(0, 8)), orders: 0, delivered: 0, cancelled: 0};
      s.orders++;
      if (status === 'delivered') s.delivered++;
      if (status === 'cancelled') s.cancelled++;
      stores.set(storeId, s);
    }
    if (typeof o.driverId === 'string' && status === 'delivered') {
      const d = drivers.get(o.driverId) ?? {delivered: 0, declined: 0};
      d.delivered++;
      drivers.set(o.driverId, d);
    }
    for (const declined of Array.isArray(o.declinedDriverIds) ? o.declinedDriverIds : []) {
      const d = drivers.get(String(declined)) ?? {delivered: 0, declined: 0};
      d.declined++;
      drivers.set(String(declined), d);
    }
  }
  const names = new Map(users.docs.map((doc) => [doc.id, String(doc.get('name') ?? '')]));
  const summarise = (m: ReturnType<typeof blank>) => ({
    ...m,
    averageOrder: m.delivered ? Math.round(m.revenue / m.delivered) : 0,
    averageDeliveryMinutes: m.deliveryMinutesCount ? Math.round(m.deliveryMinutesSum / m.deliveryMinutesCount) : null,
    cancelRate: m.total ? Math.round((m.cancelled / m.total) * 100) : 0,
  });

  // Open reports and feedback, for the dashboard card.
  const openFeedback = (await db().collection('feedback').where('status', '==', 'open').count().get()).data().count;

  return {
    range,
    labels,
    generatedAt: now,
    users: {
      totals: userTotals,
      newUsers,
      peakSignupHour: pick(signupHours, signupHours.map((_, h) => h)),
      signupHours,
      driversOnline,
      guestDevices,
    },
    orders: {
      current: summarise(current),
      previous: summarise(previous),
      series,
      hours: orderHours,
      weekdays: orderWeekdays,
      peakHour: pick(orderHours, orderHours.map((_, h) => h)),
      peakWeekday: pick(orderWeekdays, WEEKDAYS),
      topStores: [...stores.values()].sort((a, b) => b.orders - a.orders).slice(0, 5),
      topDrivers: [...drivers.entries()]
        .map(([id, d]) => ({name: names.get(id) || id.slice(0, 8), ...d}))
        .sort((a, b) => b.delivered - a.delivered).slice(0, 5),
    },
    openFeedback,
  };
});

const FEEDBACK_TYPES = new Set(['bug', 'feedback', 'complaint', 'idea']);
const FEEDBACK_APPS = new Set(['customer', 'driver', 'partner']);

/** From the apps' Help screens: a bug report or feedback (account optional). */
export const submitFeedback = onCall({region: REGION}, async (request) => {
  const type = String(request.data?.type ?? 'feedback');
  const app = String(request.data?.app ?? '');
  const message = String(request.data?.message ?? '').trim();
  if (!FEEDBACK_TYPES.has(type)) throw new HttpsError('invalid-argument', 'Unknown report type.');
  if (!FEEDBACK_APPS.has(app)) throw new HttpsError('invalid-argument', 'Unknown app.');
  if (message.length < 5 || message.length > 3000) {
    throw new HttpsError('invalid-argument', 'Write between 5 and 3,000 characters.');
  }
  const uid = request.auth?.uid ?? null;
  let user: FirebaseFirestore.DocumentData | undefined;
  if (uid) {
    const today = await db().collection('feedback').where('userId', '==', uid)
      .where('createdAt', '>=', Timestamp.fromMillis(Date.now() - DAY)).count().get();
    if (today.data().count >= 10) {
      throw new HttpsError('resource-exhausted', 'You sent many reports today. Please try again tomorrow.');
    }
    user = (await db().collection('users').doc(uid).get()).data();
  }
  const ref = await db().collection('feedback').add({
    type,
    app,
    message,
    userId: uid,
    userName: user?.name ?? null,
    userType: user?.userType ?? null,
    contact: String(request.data?.contact ?? user?.phone ?? '').slice(0, 120) || null,
    platform: String(request.data?.platform ?? '').slice(0, 20) || null,
    appVersion: String(request.data?.appVersion ?? '').slice(0, 20) || null,
    status: 'open',
    createdAt: FieldValue.serverTimestamp(),
  });
  return {id: ref.id};
});

/** Admin panel: change a report's status, add a note, or reply to its sender. */
export const updateFeedback = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const id = String(request.data?.id ?? '');
  const ref = db().collection('feedback').doc(id);
  const snapshot = await ref.get();
  if (!id || !snapshot.exists) throw new HttpsError('not-found', 'Report not found.');
  const status = String(request.data?.status ?? '');
  const updates: Record<string, unknown> = {updatedAt: FieldValue.serverTimestamp()};
  if (status) {
    if (!['open', 'in_progress', 'resolved'].includes(status)) {
      throw new HttpsError('invalid-argument', 'Unknown status.');
    }
    updates.status = status;
  }
  if (typeof request.data?.adminNote === 'string') updates.adminNote = request.data.adminNote.slice(0, 2000);
  const reply = String(request.data?.reply ?? '').trim().slice(0, 2000);
  const userId = snapshot.get('userId');
  if (reply) {
    if (typeof userId !== 'string') throw new HttpsError('failed-precondition', 'This report was sent without an account.');
    await db().collection('notifications').add({
      userId,
      title: 'رد فريق سناكو',
      message: reply,
      body: reply,
      type: 'system',
      read: false,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });
    updates.reply = reply;
    updates.repliedAt = FieldValue.serverTimestamp();
  }
  await ref.update(updates);
  return {updated: true};
});

/** Keeps a history of what admins sent (shown on the Notifications page). */
export async function logBroadcast(entry: {
  audience: string; title: string; message: string; sent: number; linkUrl?: string | null; by?: string | null;
}) {
  await db().collection('adminBroadcasts').add({...entry, at: FieldValue.serverTimestamp()})
    .catch((error) => logger.warn('Could not log broadcast', error));
}

/**
 * Admin panel: every affiliate (customer or driver), the people they brought
 * (stores and drivers) and how those are doing over the last 90 days.
 */
export const getAffiliateOverview = onCall({region: REGION, timeoutSeconds: 120}, async (request) => {
  await requireAdmin(request.auth);
  const [members, referrals, users, config] = await Promise.all([
    db().collection('affiliateMembers').get(),
    db().collection('affiliateReferrals').get(),
    db().collection('users').get(),
    db().collection('affiliateProgramConfig').doc('main').get(),
  ]);
  const usersById = new Map(users.docs.map((doc) => [doc.id, doc.data()]));
  const since = Date.now() - 90 * DAY;
  const orders = await db().collection('orders').where('createdAt', '>=', Timestamp.fromMillis(since)).get();
  const activity = new Map<string, {orders: number; delivered: number; cancelled: number; revenue: number; lastOrderAt: number | null}>();
  const bump = (id: unknown, status: string, total: number, at: number | null) => {
    if (typeof id !== 'string' || !id) return;
    const a = activity.get(id) ?? {orders: 0, delivered: 0, cancelled: 0, revenue: 0, lastOrderAt: null};
    a.orders++;
    if (status === 'delivered') { a.delivered++; a.revenue += total; }
    if (status === 'cancelled') a.cancelled++;
    if (at && (!a.lastOrderAt || at > a.lastOrderAt)) a.lastOrderAt = at;
    activity.set(id, a);
  };
  for (const doc of orders.docs) {
    const o = doc.data();
    const status = String(o.status ?? '').toLowerCase();
    const total = Number(o.total ?? 0) || 0;
    const at = millisOf(o.createdAt);
    bump(o.restaurantId, status, total, at);
    bump(o.driverId, status, total, at);
  }
  const byAffiliate = new Map<string, unknown[]>();
  for (const doc of referrals.docs) {
    const r = doc.data();
    const referred = usersById.get(doc.id);
    const list = byAffiliate.get(String(r.affiliateUid)) ?? [];
    list.push({
      id: doc.id,
      name: referred?.name ?? '(deleted account)',
      phone: referred?.phone ?? null,
      email: referred?.email ?? null,
      type: r.referredType ?? referred?.userType ?? null,
      status: r.status ?? 'pending',
      registeredAt: millisOf(r.registeredAt),
      approvedAt: millisOf(r.approvedAt),
      rejectedAt: millisOf(r.rejectedAt),
      accountActive: referred ? referred.isActive !== false && referred.rejected !== true : false,
      activity90d: activity.get(doc.id) ?? {orders: 0, delivered: 0, cancelled: 0, revenue: 0, lastOrderAt: null},
    });
    byAffiliate.set(String(r.affiliateUid), list);
  }
  const list = members.docs.map((doc) => {
    const m = doc.data();
    const u = usersById.get(doc.id);
    const brought = (byAffiliate.get(doc.id) ?? []) as {status: string; type: string; activity90d: {delivered: number; revenue: number}}[];
    return {
      id: doc.id,
      name: u?.name ?? '(deleted account)',
      phone: u?.phone ?? null,
      email: u?.email ?? null,
      userType: m.userType ?? u?.userType ?? null,
      memberNumber: m.memberNumber ?? null,
      status: m.status ?? 'active',
      enrolledAt: millisOf(m.enrolledAt),
      counts: {
        total: brought.length,
        pending: brought.filter((b) => b.status === 'pending').length,
        approved: brought.filter((b) => b.status === 'approved').length,
        rejected: brought.filter((b) => b.status === 'rejected').length,
        stores: brought.filter((b) => b.type === 'restaurant').length,
        drivers: brought.filter((b) => b.type === 'driver').length,
      },
      broughtDelivered90d: brought.reduce((sum, b) => sum + b.activity90d.delivered, 0),
      broughtRevenue90d: brought.reduce((sum, b) => sum + b.activity90d.revenue, 0),
      referrals: brought,
    };
  }).sort((a, b) => b.counts.total - a.counts.total || (a.memberNumber ?? 0) - (b.memberNumber ?? 0));
  return {
    enrolled: Number(config.get('enrolledCount') ?? members.size),
    limit: Number(config.get('enrollmentLimit') ?? 1000),
    totals: {
      affiliates: list.length,
      referrals: referrals.size,
      approved: list.reduce((s, a) => s + a.counts.approved, 0),
      pending: list.reduce((s, a) => s + a.counts.pending, 0),
    },
    affiliates: list,
  };
});
