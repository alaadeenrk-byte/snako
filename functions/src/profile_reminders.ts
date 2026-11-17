import {FieldValue, Timestamp, getFirestore} from 'firebase-admin/firestore';
import {logger} from 'firebase-functions';
import {HttpsError, onCall} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';
import {SLOTS, requireAdmin} from './guest_reminders';

// Signed-up customers, drivers and partners who stopped halfway get a
// reminder about the next thing to finish (profile, address, first order,
// store photo, menu, opening hours…), 1 to 5 times a day as set in the admin
// panel. Each topic is reminded at most MAX_PER_ISSUE times; then the next
// unfinished topic takes its place. The notification opens the screen where
// the user can fix it (its `target`).

const REGION = 'europe-west1';
const db = () => getFirestore();
const settingsRef = () => db().collection('settings').doc('profileReminders');
const STATE = 'profileReminders';
const MAX_PER_ISSUE = 10;
const DEFAULT_TIMES_PER_DAY = 1;
// New accounts get a day to finish on their own first.
const GRACE_MS = 24 * 3600 * 1000;

export interface Gap {issue: string; target: string; title: string; message: string}
type UserType = 'customer' | 'driver' | 'restaurant';

const text = (value: unknown) => typeof value === 'string' ? value.trim() : '';

/** Everything the checks need, read once (a few queries, not per user). */
interface World {
  withAddress: Set<string>;
  customersWithOrders: Set<string>;
  driversWithOrders: Set<string>;
  stores: Map<string, FirebaseFirestore.DocumentData>;
  menus: Map<string, FirebaseFirestore.DocumentData[]>;
}

async function loadWorld(): Promise<World> {
  const [addresses, orders, stores, menu] = await Promise.all([
    db().collectionGroup('addresses').select().get(),
    db().collection('orders').select('customerId', 'driverId').get(),
    db().collection('restaurants')
      .select('name', 'description', 'address', 'phone', 'imageUrl', 'openingHours').get(),
    db().collection('menuItems').select('restaurantId', 'imageUrl').get(),
  ]);
  const withAddress = new Set<string>();
  for (const doc of addresses.docs) {
    // users/{uid}/addresses/{id}
    const owner = doc.ref.parent.parent;
    if (owner?.parent.id === 'users') withAddress.add(owner.id);
  }
  const customersWithOrders = new Set<string>();
  const driversWithOrders = new Set<string>();
  for (const doc of orders.docs) {
    const customerId = doc.get('customerId');
    const driverId = doc.get('driverId');
    if (typeof customerId === 'string') customersWithOrders.add(customerId);
    if (typeof driverId === 'string') driversWithOrders.add(driverId);
  }
  const menus = new Map<string, FirebaseFirestore.DocumentData[]>();
  for (const doc of menu.docs) {
    const id = doc.get('restaurantId');
    if (typeof id !== 'string') continue;
    const list = menus.get(id) ?? [];
    list.push(doc.data());
    menus.set(id, list);
  }
  return {
    withAddress,
    customersWithOrders,
    driversWithOrders,
    stores: new Map(stores.docs.map((doc) => [doc.id, doc.data()])),
    menus,
  };
}

/** The unfinished topics of one account, most important first. */
function gapsFor(uid: string, user: FirebaseFirestore.DocumentData, world: World): Gap[] {
  const type = user.userType as UserType;
  const gaps: Gap[] = [];
  const missingDriverInfo = type === 'driver' &&
    (!text(user.vehicleType) || !text(user.licenseNumber));
  if (!text(user.phone) || missingDriverInfo) {
    gaps.push(type === 'driver'
      ? {issue: 'profile', target: '', title: 'أكمل معلوماتك كسائق',
        message: 'أضف رقم هاتفك ونوع مركبتك ورقم رخصتك لتبدأ في استقبال طلبات التوصيل.'}
      : {issue: 'profile', target: '', title: 'أكمل ملفك الشخصي',
        message: 'أضف رقم هاتفك في سناكو لتكمل حسابك.'});
  }

  if (type === 'customer') {
    if (!world.withAddress.has(uid)) {
      gaps.push({issue: 'address', target: 'addresses', title: 'أضف عنوان التوصيل',
        message: 'أضف عنوانك مرة واحدة، ويصلك طلبك بسرعة دون أن تكتبه كل مرة.'});
    }
    if (!world.customersWithOrders.has(uid)) {
      gaps.push({issue: 'first_order', target: 'restaurants', title: 'طلبك الأول ينتظرك 🍔',
        message: 'اكتشف المطاعم القريبة منك في سناكو واطلب أكلتك المفضلة الآن.'});
    }
  }

  if (type === 'driver') {
    if (!text(user.profileImageUrl)) {
      gaps.push({issue: 'photo', target: 'edit-profile', title: 'أضف صورتك الشخصية',
        message: 'الزبائن والمحلات يثقون أكثر في السائق الذي يضع صورته. أضفها في دقيقة.'});
    }
    if (!world.driversWithOrders.has(uid)) {
      gaps.push({issue: 'first_delivery', target: 'home', title: 'ابدأ في التوصيل اليوم 🛵',
        message: 'افتح سناكو وكن متاحا لتستقبل أول طلب توصيل بالقرب منك.'});
    }
  }

  if (type === 'restaurant') {
    const store = world.stores.get(uid);
    if (!store || !text(store.name) || !text(store.description) || !text(store.address)) {
      gaps.push({issue: 'store_setup', target: '', title: 'أكمل إعداد محلك',
        message: 'أضف اسم محلك ووصفه وعنوانه ليظهر للزبائن في سناكو.'});
      return gaps;
    }
    const menu = world.menus.get(uid) ?? [];
    if (menu.length === 0) {
      gaps.push({issue: 'menu', target: 'menu', title: 'أضف أطباقك الأولى',
        message: 'الزبائن لا يستطيعون الطلب من محلك حتى تضيف أطباقك. أضفها الآن.'});
    }
    if (!text(store.imageUrl)) {
      gaps.push({issue: 'store_photo', target: 'edit-profile', title: 'أضف صورة لمحلك',
        message: 'المحلات التي لها صورة تجذب زبائن أكثر. أضف صورة واجهة محلك.'});
    }
    if (!store.openingHours || typeof store.openingHours !== 'object') {
      gaps.push({issue: 'hours', target: 'opening-hours', title: 'حدد أوقات عمل محلك',
        message: 'حدد أوقات العمل ليعرف الزبائن متى يمكنهم الطلب منك.'});
    }
    const withoutPhoto = menu.filter((item) => !text(item.imageUrl)).length;
    if (withoutPhoto > 0) {
      gaps.push({issue: 'dish_photos', target: 'menu', title: 'أضف صورا لأطباقك',
        message: `لديك ${withoutPhoto} من الأطباق بدون صورة. الصور تجعل الزبائن يطلبون أكثر.`});
    }
    if (menu.length > 0 && menu.length < 3) {
      gaps.push({issue: 'more_dishes', target: 'menu', title: 'أضف أطباقا أخرى',
        message: 'كلما كانت قائمتك أغنى، زادت طلباتك. أضف أطباقا ومشروبات أخرى.'});
    }
  }
  return gaps;
}

/** Accounts that can be reminded, with their unfinished topics. */
async function findIncompleteAccounts(loaded?: World) {
  const [users, world] = await Promise.all([
    db().collection('users').where('userType', 'in', ['customer', 'driver', 'restaurant']).get(),
    loaded ?? loadWorld(),
  ]);
  const now = Date.now();
  const results: {uid: string; userType: UserType; gaps: Gap[]}[] = [];
  for (const doc of users.docs) {
    const user = doc.data();
    const created = user.createdAt as Timestamp | undefined;
    const eligible = user.isActive !== false && user.banned !== true && user.rejected !== true &&
      !user.deletionDate && (!created || now - created.toMillis() > GRACE_MS);
    if (!eligible) continue;
    const gaps = gapsFor(doc.id, user, world);
    if (gaps.length > 0) results.push({uid: doc.id, userType: user.userType as UserType, gaps});
  }
  return results;
}

async function readSettings() {
  const data = (await settingsRef().get()).data() ?? {};
  const times = Number(data.timesPerDay ?? DEFAULT_TIMES_PER_DAY);
  return {
    enabled: data.enabled !== false,
    timesPerDay: Number.isInteger(times) && times >= 1 && times <= 5 ? times : DEFAULT_TIMES_PER_DAY,
  };
}

/** Sends each account the reminder for its first topic not yet used up. */
async function sendReminders(onlyType?: string) {
  const accounts = (await findIncompleteAccounts())
    .filter((entry) => !onlyType || entry.userType === onlyType);
  let sent = 0;
  for (const account of accounts) {
    const stateRef = db().collection(STATE).doc(account.uid);
    const state = (await stateRef.get()).data() ?? {};
    const counts = (state.counts ?? {}) as Record<string, number>;
    const gap = account.gaps.find((g) => (counts[g.issue] ?? 0) < MAX_PER_ISSUE);
    if (!gap) continue;
    const last = state.lastAt as Timestamp | undefined;
    if (last && Date.now() - last.toMillis() < 50 * 60 * 1000) continue;
    const notificationRef = db().collection('notifications').doc(`profile-reminder-${account.uid}-${Date.now()}`);
    const batch = db().batch();
    // Only the latest reminder stays in the user's notification list.
    if (typeof state.lastNotificationId === 'string') {
      batch.delete(db().collection('notifications').doc(state.lastNotificationId));
    }
    batch.set(notificationRef, {
      userId: account.uid,
      title: gap.title,
      message: gap.message,
      body: gap.message,
      type: 'profile_reminder',
      issue: gap.issue,
      ...(gap.target ? {target: gap.target} : {}),
      read: false,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });
    batch.set(stateRef, {
      counts: {...counts, [gap.issue]: (counts[gap.issue] ?? 0) + 1},
      lastIssue: gap.issue,
      lastAt: FieldValue.serverTimestamp(),
      lastNotificationId: notificationRef.id,
    }, {merge: true});
    await batch.commit();
    sent++;
  }
  return {sent, accounts: accounts.length};
}

export const sendProfileReminders = onSchedule(
  {schedule: 'every 1 hours', timeZone: 'Africa/Algiers', region: REGION, timeoutSeconds: 540},
  async () => {
    const settings = await readSettings();
    if (!settings.enabled) return;
    const hour = Number(new Intl.DateTimeFormat('en-GB', {
      hour: 'numeric', hour12: false, timeZone: 'Africa/Algiers',
    }).format(new Date()));
    if (!SLOTS[settings.timesPerDay].includes(hour)) return;
    const result = await sendReminders();
    logger.info('Profile reminders sent', {hour, ...result});
  },
);

/** Admin panel: who is unfinished, on what, and the reminder settings. */
export const getProfileRemindersSummary = onCall({region: REGION, timeoutSeconds: 300}, async (request) => {
  await requireAdmin(request.auth);
  const world = await loadWorld();
  const accounts = await findIncompleteAccounts(world);
  const byIssue: Record<string, Record<string, number>> = {customer: {}, driver: {}, restaurant: {}};
  const totals: Record<string, number> = {customer: 0, driver: 0, restaurant: 0};
  for (const account of accounts) {
    totals[account.userType]++;
    for (const gap of account.gaps) {
      byIssue[account.userType][gap.issue] = (byIssue[account.userType][gap.issue] ?? 0) + 1;
    }
  }
  return {
    totals, byIssue, settings: await readSettings(), slots: SLOTS, maxPerIssue: MAX_PER_ISSUE,
    accounts: await describeAccounts(accounts, world),
  };
});

const millis = (value: unknown) => value instanceof Timestamp ? value.toMillis() : null;

/**
 * Admin panel: one row per unfinished account, so the team can open it, see
 * what is missing and contact the person. Name, phone and email come from the
 * users list the panel already reads; this adds what only the server works
 * out (store setup, menu, reminders already sent).
 */
async function describeAccounts(
  accounts: {uid: string; userType: UserType; gaps: Gap[]}[],
  world: World,
) {
  if (accounts.length === 0) return [];
  const states = await db().getAll(...accounts.map((a) => db().collection(STATE).doc(a.uid)));
  return accounts.map((account, i) => {
    const state = states[i].data() ?? {};
    const counts = (state.counts ?? {}) as Record<string, number>;
    const row: Record<string, unknown> = {
      uid: account.uid,
      userType: account.userType,
      issues: account.gaps.map((gap) => gap.issue),
      remindersSent: Object.values(counts).reduce((sum, n) => sum + (Number(n) || 0), 0),
      lastReminderAt: millis(state.lastAt),
    };
    if (account.userType === 'restaurant') {
      const store = world.stores.get(account.uid);
      const menu = world.menus.get(account.uid) ?? [];
      row.store = store ? {
        name: text(store.name),
        description: text(store.description),
        address: text(store.address),
        phone: text(store.phone),
        hasPhoto: !!text(store.imageUrl),
        hasHours: !!store.openingHours && typeof store.openingHours === 'object',
        dishes: menu.length,
        dishesWithoutPhoto: menu.filter((item) => !text(item.imageUrl)).length,
      } : null;
    }
    return row;
  });
}

export const updateProfileReminderSettings = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const timesPerDay = Number(request.data?.timesPerDay);
  if (!Number.isInteger(timesPerDay) || timesPerDay < 1 || timesPerDay > 5) {
    throw new HttpsError('invalid-argument', 'Choose 1 to 5 reminders a day.');
  }
  await settingsRef().set({
    enabled: request.data?.enabled !== false,
    timesPerDay,
    updatedAt: FieldValue.serverTimestamp(),
  }, {merge: true});
  return readSettings();
});

/** Admin panel: send the reminders now instead of waiting for the timer. */
export const sendProfileRemindersNow = onCall({region: REGION, timeoutSeconds: 540}, async (request) => {
  await requireAdmin(request.auth);
  const type = String(request.data?.userType ?? 'all');
  if (!['all', 'customer', 'driver', 'restaurant'].includes(type)) {
    throw new HttpsError('invalid-argument', 'Unknown user type.');
  }
  return sendReminders(type === 'all' ? undefined : type);
});
