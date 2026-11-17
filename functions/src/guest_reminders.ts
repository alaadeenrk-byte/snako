import {createHash} from 'crypto';
import {FieldValue, Timestamp, getFirestore} from 'firebase-admin/firestore';
import {getMessaging} from 'firebase-admin/messaging';
import {logger} from 'firebase-functions';
import {HttpsError, onCall} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';
import {cleanDevice, deviceFilterFrom, matchesDeviceFilter, tagsFor} from './devices';

// Devices that opened a Snako app (web or Android) and allowed notifications
// but never signed up. They get a sign-up reminder suited to their app 1 to 5
// times a day (chosen in the admin panel), during the day in Algeria, for 30
// days. A device leaves the list as soon as someone signs in on it.

const REGION = 'europe-west1';
// Looked up on use: the app is initialised in index.ts after imports load.
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});
const DEVICES = 'guestDevices';
// Devices someone has signed in on (only a fingerprint of the push token).
const ACCOUNT_DEVICES = 'accountDevices';
const settingsRef = () => db.collection('settings').doc('guestReminders');
const APPS = ['customer', 'driver', 'partner'] as const;
type GuestApp = typeof APPS[number];
const REMIND_FOR_DAYS = 30;
const DEFAULT_TIMES_PER_DAY = 2;

const ADMIN_EMAILS = new Set([
  'taskili0023@gmail.com', 'reddeen37@gmail.com',
  'red1one001@gmail.com', 'enginix.cad@gmail.com',
  'berrbilal39@gmail.com', 'bessaoudmm@gmail.com',
]);

const APP_LINKS: Record<GuestApp, string> = {
  customer: 'https://food-delivery-mvp-2026-customer.web.app/#/home',
  driver: 'https://food-delivery-mvp-2026-driver.web.app/#/register',
  partner: 'https://food-delivery-mvp-2026-restaurant.web.app/#/register',
};

// Hours (Algeria time) at which reminders go out, for 1 to 5 a day.
export const SLOTS: Record<number, number[]> = {
  1: [13],
  2: [12, 19],
  3: [11, 15, 20],
  4: [10, 13, 17, 20],
  5: [10, 12, 15, 18, 21],
};

interface Reminder {title: string; message: string; actionUrl?: string; actionLabel?: string}

// Shown in turn, one per reminder, by the app the device opened.
const REMINDERS: Record<GuestApp, Reminder[]> = {
  customer: [
    {title: 'جوعان؟ 🍔', message: 'سجّل في سناكو واطلب أكلتك المفضلة من أقرب المطاعم إليك.'},
    {title: 'مطاعم في انتظارك', message: 'اكتشف المطاعم والأطباق في مدينتك، وأنشئ حسابك في دقيقة.'},
    {title: 'طلبك الأول ينتظرك', message: 'أنشئ حسابك في سناكو واطلب الآن، ونوصلك الطلب حتى الباب.'},
  ],
  driver: [
    {title: 'اربح مع سناكو 🛵', message: 'سجّل كسائق توصيل وابدأ في استقبال الطلبات في مدينتك.'},
    {title: 'طلبات توصيل بالقرب منك', message: 'أنشئ حسابك كسائق في سناكو واربح من كل توصيلة.'},
    {title: 'اعمل في الوقت الذي يناسبك', message: 'سجّل في سناكو، وتوصّل حين تريد وأين تريد.'},
  ],
  partner: [
    {title: 'سجّل محلك في سناكو 🏪', message: 'استقبل طلبات الزبائن اليوم: أنشئ حساب محلك في دقائق.'},
    {
      title: 'كيف تنشئ حساب محلك؟',
      message: 'شاهد الفيديو القصير وابدأ في استقبال الطلبات.',
      actionUrl: 'https://www.youtube.com/watch?v=11vo32V-K58',
      actionLabel: 'شاهد الفيديو',
    },
    {title: 'زبائن جدد لمحلك', message: 'آلاف الزبائن يبحثون عن الأكل قربهم. سجّل محلك في سناكو الآن.'},
  ],
};

const deviceId = (token: string) =>
  createHash('sha256').update(token).digest('hex').slice(0, 40);

export async function requireAdmin(auth: {uid: string; token: Record<string, unknown>} | undefined) {
  if (!auth) throw new HttpsError('unauthenticated', 'Sign in as an admin.');
  const email = auth.token.email;
  const verifiedAdmin = typeof email === 'string' && ADMIN_EMAILS.has(email)
    && auth.token.email_verified === true;
  if (!verifiedAdmin && !(await db.collection('admins').doc(auth.uid).get()).exists) {
    throw new HttpsError('permission-denied', 'Admin access required.');
  }
}

async function readSettings() {
  const data = (await settingsRef().get()).data() ?? {};
  const times = Number(data.timesPerDay ?? DEFAULT_TIMES_PER_DAY);
  return {
    enabled: data.enabled !== false,
    timesPerDay: Number.isInteger(times) && times >= 1 && times <= 5 ? times : DEFAULT_TIMES_PER_DAY,
  };
}

/** Called when a device registers for an account: it is no longer a guest. */
export async function forgetGuestDevice(token: string) {
  const id = deviceId(token);
  await db.collection(DEVICES).doc(id).delete().catch(() => undefined);
  // Remembered, so the device is not counted as a guest after a sign-out.
  await db.collection(ACCOUNT_DEVICES).doc(id)
    .set({seenAt: FieldValue.serverTimestamp()}).catch(() => undefined);
}

/** Sends one notification per device; drops devices whose token is dead. */
async function sendToDevices(
  devices: FirebaseFirestore.QueryDocumentSnapshot[],
  pick: (app: GuestApp, sent: number) => Reminder,
  countAsReminder: boolean,
) {
  let sent = 0;
  for (let offset = 0; offset < devices.length; offset += 400) {
    const chunk = devices.slice(offset, offset + 400);
    const messages = chunk.map((doc) => {
      const app = doc.get('app') as GuestApp;
      const reminder = pick(app, Number(doc.get('remindersSent') ?? 0));
      const data: Record<string, string> = {
        type: 'guest_reminder',
        title: reminder.title,
        message: reminder.message,
        link: reminder.actionUrl ?? APP_LINKS[app],
        ...(reminder.actionLabel ? {actionLabel: reminder.actionLabel} : {}),
      };
      return {
        token: String(doc.get('token')),
        data,
        android: {
          priority: 'high' as const,
          notification: {
            title: reminder.title,
            body: reminder.message,
            channelId: 'snako_notifications_v3',
            sound: 'snako_notification',
          },
        },
        apns: {payload: {aps: {alert: {title: reminder.title, body: reminder.message}, sound: 'default'}}},
        webpush: {headers: {Urgency: 'normal'}},
      };
    });
    const result = await getMessaging().sendEach(messages);
    const batch = db.batch();
    result.responses.forEach((response, index) => {
      const ref = chunk[index].ref;
      if (response.success) {
        sent++;
        if (countAsReminder) {
          batch.update(ref, {remindersSent: FieldValue.increment(1), lastReminderAt: FieldValue.serverTimestamp()});
        } else {
          batch.update(ref, {lastAdminMessageAt: FieldValue.serverTimestamp()});
        }
      } else if (
        response.error?.code === 'messaging/invalid-registration-token' ||
        response.error?.code === 'messaging/registration-token-not-registered'
      ) {
        batch.delete(ref);
      }
    });
    await batch.commit();
  }
  return sent;
}

/** Filter words for a not-signed-up device (older ones only have a platform). */
function guestTags(doc: FirebaseFirestore.QueryDocumentSnapshot): string[] {
  const saved = doc.get('deviceTags');
  if (Array.isArray(saved) && saved.length > 0) return saved;
  const platform = String(doc.get('platform') ?? 'web');
  return platform === 'web' ? ['web'] : [platform, 'app'];
}

/** " (ios, web)" for the history list; empty with no filter. */
export function deviceLabel(filter: {os: string; kind: string}): string {
  const parts = [filter.os, filter.kind].filter((part) => part !== 'any');
  return parts.length ? ` (${parts.join(', ')})` : '';
}

/** A device opened an app without an account (no sign-in needed). */
export const registerGuestDevice = onCall({region: REGION}, async (request) => {
  const token = String(request.data?.token ?? '').trim();
  const app = String(request.data?.app ?? '') as GuestApp;
  const platform = String(request.data?.platform ?? 'web').toLowerCase().slice(0, 20);
  if (token.length < 80 || token.length > 5000) {
    throw new HttpsError('invalid-argument', 'Invalid push token.');
  }
  if (!APPS.includes(app)) throw new HttpsError('invalid-argument', 'Unknown app.');
  // A device already used by an account is not a guest.
  const owners = await db.collection('users').where('fcmTokens', 'array-contains', token).limit(1).get();
  if (!owners.empty) return {registered: false};
  if ((await db.collection(ACCOUNT_DEVICES).doc(deviceId(token)).get()).exists) {
    return {registered: false};
  }
  const ref = db.collection(DEVICES).doc(deviceId(token));
  const existing = await ref.get();
  const device = cleanDevice(request.data?.device);
  await ref.set({
    token,
    app,
    platform,
    ...(device ? {device, deviceTags: tagsFor(device)} : {}),
    lastSeenAt: FieldValue.serverTimestamp(),
    ...(existing.exists ? {} : {firstSeenAt: FieldValue.serverTimestamp(), remindersSent: 0}),
  }, {merge: true});
  return {registered: true};
});

/** Every hour: send the sign-up reminder when it is one of today's slots. */
export const sendGuestReminders = onSchedule(
  {schedule: 'every 1 hours', timeZone: 'Africa/Algiers', region: REGION},
  async () => {
    const settings = await readSettings();
    if (!settings.enabled) return;
    const hour = Number(new Intl.DateTimeFormat('en-GB', {
      hour: 'numeric', hour12: false, timeZone: 'Africa/Algiers',
    }).format(new Date()));
    if (!SLOTS[settings.timesPerDay].includes(hour)) return;
    const since = Timestamp.fromMillis(Date.now() - REMIND_FOR_DAYS * 24 * 3600 * 1000);
    const recent = Date.now() - 50 * 60 * 1000;
    const devices = (await db.collection(DEVICES).where('firstSeenAt', '>=', since).get()).docs
      .filter((doc) => {
        const last = doc.get('lastReminderAt') as Timestamp | undefined;
        return APPS.includes(doc.get('app')) && (!last || last.toMillis() < recent);
      });
    const sent = await sendToDevices(
      devices,
      (app, count) => REMINDERS[app][count % REMINDERS[app].length],
      true,
    );
    logger.info('Guest sign-up reminders sent', {hour, devices: devices.length, sent});
  },
);

/** Admin panel: how many devices never signed up, and the reminder settings. */
export const getGuestDevicesSummary = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const snapshot = await db.collection(DEVICES).get();
  const counts: Record<string, Record<string, number>> = {};
  for (const app of APPS) counts[app] = {total: 0};
  const devices = snapshot.docs.map((doc) => {
    const app = String(doc.get('app'));
    const platform = String(doc.get('platform') ?? 'web');
    if (counts[app]) {
      counts[app].total++;
      counts[app][platform] = (counts[app][platform] ?? 0) + 1;
    }
    const millis = (field: string) => (doc.get(field) as Timestamp | undefined)?.toMillis() ?? null;
    const device = doc.get('device') as Record<string, unknown> | undefined;
    return {
      app,
      platform,
      os: (device?.os as string | undefined) ?? (platform === 'web' ? null : platform),
      kind: (device?.kind as string | undefined) ?? (platform === 'web' ? 'web' : 'app'),
      browser: (device?.browser as string | undefined) ?? null,
      homeScreen: device?.homeScreen === true,
      firstSeenAt: millis('firstSeenAt'),
      lastSeenAt: millis('lastSeenAt'),
      lastReminderAt: millis('lastReminderAt'),
      remindersSent: Number(doc.get('remindersSent') ?? 0),
    };
  }).sort((a, b) => (b.lastSeenAt ?? 0) - (a.lastSeenAt ?? 0)).slice(0, 1000);
  return {counts, devices, settings: await readSettings(), slots: SLOTS, remindForDays: REMIND_FOR_DAYS};
});

export const updateGuestReminderSettings = onCall({region: REGION}, async (request) => {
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

/** Admin panel: send your own message to devices that never signed up. */
export const sendGuestNotification = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth);
  const app = String(request.data?.app ?? 'all');
  if (app !== 'all' && !APPS.includes(app as GuestApp)) {
    throw new HttpsError('invalid-argument', 'Unknown app.');
  }
  const title = String(request.data?.title ?? '').trim().slice(0, 120) || 'Snako';
  const message = String(request.data?.message ?? '').trim().slice(0, 2000);
  if (!message) throw new HttpsError('invalid-argument', 'Write a message.');
  const rawLink = String(request.data?.linkUrl ?? '').trim();
  if (rawLink && !/^https:\/\/\S+$/.test(rawLink)) {
    throw new HttpsError('invalid-argument', 'The link must be a full https:// address.');
  }
  const actionLabel = rawLink
    ? (String(request.data?.linkLabel ?? '').trim().slice(0, 40) || 'فتح الرابط')
    : undefined;
  const query = app === 'all' ? db.collection(DEVICES) : db.collection(DEVICES).where('app', '==', app);
  const filter = deviceFilterFrom(request.data);
  const devices = (await query.get()).docs
    .filter((doc) => matchesDeviceFilter(guestTags(doc), filter.os, filter.kind));
  const sent = await sendToDevices(
    devices,
    () => ({title, message, ...(rawLink ? {actionUrl: rawLink, actionLabel} : {})}),
    false,
  );
  // History for the admin panel's Notifications page.
  await db.collection('adminBroadcasts').add({
    audience: `not-signed-up:${app}${deviceLabel(filter)}`, title, message, sent,
    linkUrl: rawLink || null, by: request.auth?.token.email ?? null,
    at: FieldValue.serverTimestamp(),
  }).catch(() => undefined);
  return {sent, devices: devices.length};
});
