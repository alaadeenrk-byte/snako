import './global_options';
import {FieldValue, Timestamp, getFirestore} from 'firebase-admin/firestore';
import {initializeApp} from 'firebase-admin/app';
import {getMessaging} from 'firebase-admin/messaging';
import {getFunctions} from 'firebase-admin/functions';
import {logger} from 'firebase-functions';
import {
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentWritten,
} from 'firebase-functions/v2/firestore';
import {onCall, onRequest, HttpsError} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';
import {onTaskDispatched} from 'firebase-functions/v2/tasks';
import {
  isQualifyingRestaurantDay,
  shouldNotifyAdmin,
} from './affiliate_metrics';
import {
  isEligiblePublicAccount,
  toPublicDriverProfile,
  toPublicMenuItem,
  toPublicRestaurantProfile,
} from './public_profiles';
import {escapeHtml, renderPublicSharePage} from './public_share_page';
import {shouldBeOpen} from './opening_hours';
import {deviceLabel, forgetGuestDevice} from './guest_reminders';
import {accountTags, deviceFilterFrom, matchesDeviceFilter} from './devices';
import {isAdminSession} from './partner_setup';
import {logBroadcast, purgeAccount} from './admin_dashboard';
import {algeriaDayKey, nextMissedOrderCount, nextStoreResponseTask} from './order_response_policy';

initializeApp();

const db = getFirestore();
const REGION = 'europe-west1';
const AFFILIATE_LIMIT = 1000;
const REFERRAL_ELIGIBLE_TYPES = new Set(['restaurant', 'driver']);
const storeResponseQueue = getFunctions().taskQueue(
  'locations/europe-west1/functions/processStoreResponseTask',
);
const CUSTOMER_HOST = 'https://food-delivery-mvp-2026-customer.web.app';
const ADMIN_EMAILS = new Set([
  'taskili0023@gmail.com', 'reddeen37@gmail.com',
  'red1one001@gmail.com', 'enginix.cad@gmail.com',
  'berrbilal39@gmail.com', 'bessaoudmm@gmail.com',
]);

async function requireAdmin(auth: {uid: string; token: Record<string, unknown>} | undefined) {
  if (!auth) throw new HttpsError('unauthenticated', 'Sign in as an admin.');
  const email = auth.token.email;
  const verifiedAdmin = typeof email === 'string' && ADMIN_EMAILS.has(email)
    && auth.token.email_verified === true;
  if (!verifiedAdmin && !(await db.collection('admins').doc(auth.uid).get()).exists) {
    throw new HttpsError('permission-denied', 'Admin access required.');
  }
  return auth.uid;
}

export const requestAccountDeletion = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const uid = request.auth.uid;
  const userRef = db.collection('users').doc(uid);
  const snapshot = await userRef.get();
  if (!snapshot.exists) throw new HttpsError('not-found', 'Account not found.');
  const user = snapshot.data()!;
  if (user.deletionRequestedAt) return {deletionDate: user.deletionDate};
  const deletionDate = Timestamp.fromDate(new Date(Date.now() + 60 * 24 * 60 * 60 * 1000));
  await userRef.update({
    deletionRequestedAt: FieldValue.serverTimestamp(),
    deletionDate,
    isActive: false,
    updatedAt: FieldValue.serverTimestamp(),
  });
  if (user.userType === 'restaurant') {
    const restaurantRef = db.collection('restaurants').doc(uid);
    const restaurant = await restaurantRef.get();
    if (restaurant.exists) await restaurantRef.set({isOpenBeforeDeletion: restaurant.get('isOpen') === true, isOpen: false, updatedAt: FieldValue.serverTimestamp()}, {merge: true});
  }
  return {deletionDate};
});

// Called on every successful app sign-in. A deleted profile is restored within
// its 60-day window; disabled accounts remain inaccessible until an admin restores them.
export const restoreAccountOnSignIn = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const uid = request.auth.uid;
  const userRef = db.collection('users').doc(uid);
  const snapshot = await userRef.get();
  if (!snapshot.exists) return {active: true};
  const user = snapshot.data()!;
  if (user.banned === true) throw new HttpsError('permission-denied', 'This account is banned. Contact support.');
  if (user.deletionDate && (user.deletionDate as Timestamp).toMillis() <= Date.now()) {
    throw new HttpsError('permission-denied', 'The account recovery period has ended.');
  }
  if (user.deletionRequestedAt || user.isActive === false) {
    await userRef.update({deletionRequestedAt: FieldValue.delete(), deletionDate: FieldValue.delete(), isActive: true, updatedAt: FieldValue.serverTimestamp()});
    if (user.userType === 'restaurant') {
      const restaurantRef = db.collection('restaurants').doc(uid);
      const restaurant = await restaurantRef.get();
      if (restaurant.exists) await restaurantRef.set({isOpen: restaurant.get('isOpenBeforeDeletion') === true, isOpenBeforeDeletion: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
    }
  }
  return {active: true};
});

export const adminAccountAction = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth ?? undefined);
  const uid = String(request.data?.uid ?? '');
  const action = String(request.data?.action ?? '');
  if (!uid || !['ban', 'unban', 'delete', 'restore'].includes(action)) {
    throw new HttpsError('invalid-argument', 'Choose an account and a valid action.');
  }
  const userRef = db.collection('users').doc(uid);
  const snapshot = await userRef.get();
  if (!snapshot.exists) throw new HttpsError('not-found', 'Account not found.');
  const user = snapshot.data()!;
  if (action === 'ban') await userRef.update({banned: true, isActive: false, updatedAt: FieldValue.serverTimestamp()});
  if (action === 'unban') await userRef.update({banned: false, isActive: true, updatedAt: FieldValue.serverTimestamp()});
  if (action === 'delete') {
    const deletionDate = Timestamp.fromDate(new Date(Date.now() + 60 * 24 * 60 * 60 * 1000));
    await userRef.update({deletionRequestedAt: FieldValue.serverTimestamp(), deletionDate, isActive: false, updatedAt: FieldValue.serverTimestamp()});
    if (user.userType === 'restaurant') {
      const restaurantRef = db.collection('restaurants').doc(uid);
      const restaurant = await restaurantRef.get();
      if (restaurant.exists) await restaurantRef.set({isOpenBeforeDeletion: restaurant.get('isOpen') === true, isOpen: false}, {merge: true});
    }
  }
  if (action === 'restore') {
    await userRef.update({banned: false, deletionRequestedAt: FieldValue.delete(), deletionDate: FieldValue.delete(), isActive: true, updatedAt: FieldValue.serverTimestamp()});
    if (user.userType === 'restaurant') {
      const restaurantRef = db.collection('restaurants').doc(uid);
      const restaurant = await restaurantRef.get();
      if (restaurant.exists) await restaurantRef.set({isOpen: restaurant.get('isOpenBeforeDeletion') === true, isOpenBeforeDeletion: FieldValue.delete(), updatedAt: FieldValue.serverTimestamp()}, {merge: true});
    }
  }
  return {success: true};
});

export const sendSystemNotification = onCall({region: REGION}, async (request) => {
  await requireAdmin(request.auth ?? undefined);
  const message = String(request.data?.message ?? '').trim();
  const role = String(request.data?.role ?? 'all');
  if (!message || message.length > 2000) throw new HttpsError('invalid-argument', 'Message must contain 1–2,000 characters.');
  if (!['all', 'driver', 'customer', 'restaurant', 'affiliate'].includes(role)) throw new HttpsError('invalid-argument', 'Choose a valid audience.');
  // Optional link, shown to the user as a button that opens it.
  const rawLink = String(request.data?.linkUrl ?? '').trim();
  let actionUrl: string | null = null;
  if (rawLink) {
    try {
      const url = new URL(rawLink);
      if (url.protocol !== 'https:') throw new Error('not https');
      actionUrl = url.toString();
    } catch {
      throw new HttpsError('invalid-argument', 'The link must be a full https:// address.');
    }
  }
  const actionLabel = actionUrl
    ? (String(request.data?.linkLabel ?? '').trim().slice(0, 40) || 'فتح الرابط')
    : null;
  let targetIds: Set<string>;
  // One specific user (the admin panel's per-user Send notification button).
  const singleUserId = typeof request.data?.userId === 'string' ? request.data.userId.trim() : '';
  if (singleUserId) {
    if (!(await db.collection('users').doc(singleUserId).get()).exists) {
      throw new HttpsError('not-found', 'This user no longer exists.');
    }
    targetIds = new Set([singleUserId]);
  } else if (role === 'affiliate') {
    const affiliates = await db.collection('affiliateMembers').where('status', '==', 'active').get();
    targetIds = new Set(affiliates.docs.map((doc) => doc.id));
  } else {
    const users = role === 'all' ? await db.collection('users').where('isActive', '==', true).get()
      : await db.collection('users').where('userType', '==', role).where('isActive', '==', true).get();
    targetIds = new Set(users.docs.map((doc) => doc.id));
    if (role === 'all') {
      const affiliates = await db.collection('affiliateMembers').where('status', '==', 'active').get();
      affiliates.docs.forEach((doc) => targetIds.add(doc.id));
    }
  }
  // Only accounts on the chosen system / device type.
  const filter = deviceFilterFrom(request.data);
  if (!singleUserId && (filter.os !== 'any' || filter.kind !== 'any')) {
    const refs = [...targetIds].map((id) => db.collection('users').doc(id));
    const kept = new Set<string>();
    for (let offset = 0; offset < refs.length; offset += 300) {
      const docs = await db.getAll(...refs.slice(offset, offset + 300));
      for (const doc of docs) {
        if (doc.exists && matchesDeviceFilter(accountTags(doc.data()!), filter.os, filter.kind)) {
          kept.add(doc.id);
        }
      }
    }
    targetIds = kept;
  }
  const userIds = [...targetIds];
  for (let offset = 0; offset < userIds.length; offset += 450) {
    const batch = db.batch();
    for (const userId of userIds.slice(offset, offset + 450)) {
      const ref = db.collection('notifications').doc();
      batch.set(ref, {userId, title: String(request.data?.title ?? 'Snako').slice(0, 120), message, body: message, type: 'system', read: false, isRead: false, createdAt: FieldValue.serverTimestamp(), ...(actionUrl ? {actionUrl, actionLabel} : {})});
    }
    await batch.commit();
  }
  await logBroadcast({
    audience: singleUserId ? `user:${singleUserId}` : role + deviceLabel(filter),
    title: String(request.data?.title ?? 'Snako').slice(0, 120),
    message,
    sent: targetIds.size,
    linkUrl: actionUrl,
    by: request.auth?.token.email as string | undefined ?? null,
  });
  return {sent: targetIds.size};
});

export const registerPushToken = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  // An admin setting up a store must never receive the partner's alerts.
  if (isAdminSession(request.auth)) return {registered: false};
  const token = String(request.data?.token ?? '').trim();
  const platform = String(request.data?.platform ?? 'web').toLowerCase();
  if (token.length < 80 || token.length > 5000) {
    throw new HttpsError('invalid-argument', 'Invalid push token.');
  }
  const userRef = db.collection('users').doc(request.auth.uid);
  const userSnapshot = await userRef.get();
  if (!userSnapshot.exists || userSnapshot.get('isActive') === false || userSnapshot.get('banned') === true) {
    throw new HttpsError('permission-denied', 'This account cannot register for notifications.');
  }
  const tokenOwners = await db.collection('users').where('fcmTokens', 'array-contains', token).get();
  const batch = db.batch();
  for (const owner of tokenOwners.docs) {
    if (owner.id !== request.auth.uid) batch.update(owner.ref, {fcmTokens: FieldValue.arrayRemove(token)});
  }
  batch.set(userRef, {
    fcmTokens: FieldValue.arrayUnion(token),
    fcmTokenPlatforms: {[token]: platform},
    pushTokenUpdatedAt: FieldValue.serverTimestamp(),
  }, {merge: true});
  await batch.commit();
  // Signed in on this device: stop the guest sign-up reminders.
  await forgetGuestDevice(token);
  return {registered: true};
});

export const completePermissionSetup = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const userRef = db.collection('users').doc(request.auth.uid);
  const user = await userRef.get();
  if (!user.exists || user.get('isActive') === false || user.get('banned') === true) {
    throw new HttpsError('permission-denied', 'This account cannot complete setup.');
  }
  const tokens = user.get('fcmTokens');
  if (!Array.isArray(tokens) || tokens.length === 0) {
    throw new HttpsError('failed-precondition', 'Enable notifications before continuing.');
  }
  await userRef.update({
    permissionSetupComplete: true,
    permissionsSetupAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  return {complete: true};
});

export const unregisterPushToken = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  const token = String(request.data?.token ?? '').trim();
  if (token.length < 80 || token.length > 5000) return {removed: false};
  await db.collection('users').doc(request.auth.uid).update({
    fcmTokens: FieldValue.arrayRemove(token),
    pushTokenUpdatedAt: FieldValue.serverTimestamp(),
  });
  return {removed: true};
});

// Opening this link (a tapped browser notification) shows the notification,
// or the order it is about, highlighted in the app.
const appUrlForUser = (
  userType: string | undefined,
  notificationId: string,
  orderId: string | null = null,
) => {
  const route = userType === 'driver'
    ? 'https://food-delivery-mvp-2026-driver.web.app/#/home'
    : userType === 'restaurant'
      ? 'https://food-delivery-mvp-2026-restaurant.web.app/#/home'
      : `${CUSTOMER_HOST}/#/home`;
  const order = orderId ? `&orderId=${encodeURIComponent(orderId)}` : '';
  return `${route}?notificationId=${encodeURIComponent(notificationId)}${order}`;
};

function taskIdFor(orderId: string, suffix: string): string {
  return `${orderId.split('').reverse().join('')}-${suffix}`;
}

async function enqueueStoreResponseTask(
  orderId: string,
  data: Record<string, string | number>,
  scheduleTime: Date,
  taskId: string,
) {
  try {
    await storeResponseQueue.enqueue({orderId, ...data}, {scheduleTime, id: taskId});
  } catch (error) {
    const code = (error as {code?: string}).code ?? '';
    if (code.includes('already-exists') || code.includes('ALREADY_EXISTS')) return;
    throw error;
  }
}

async function sendOrderAlert(
  userId: string,
  orderId: string,
  title: string,
  body: string,
  renotify: boolean,
) {
  const userRef = db.collection('users').doc(userId);
  const userSnapshot = await userRef.get();
  if (!userSnapshot.exists) return;
  const user = userSnapshot.data()!;
  const tokens = [...new Set([
    ...(Array.isArray(user.fcmTokens) ? user.fcmTokens : []),
    ...(typeof user.fcmToken === 'string' ? [user.fcmToken] : []),
  ].filter((token): token is string => typeof token === 'string' && token.length > 0))];
  if (tokens.length === 0) return;
  const target = user.userType === 'restaurant'
    ? 'https://food-delivery-mvp-2026-restaurant.web.app/#/orders'
    : 'https://food-delivery-mvp-2026-driver.web.app/#/home';
  const data = {
    type: 'order_update', orderId, userId, link: target, isOrderReminder: 'true',
    title, message: body, renotify: String(renotify),
  };
  // No top-level notification: browsers get data only and the Snako service
  // worker plays the Snako sound; phones use the Snako sound channel.
  const result = await getMessaging().sendEachForMulticast({
    tokens,
    data,
    android: {
      priority: 'high',
      notification: {
        title, body,
        channelId: 'snako_notifications_v3',
        sound: 'snako_notification',
        tag: `snako-order-${orderId}`,
      },
    },
    apns: {payload: {aps: {alert: {title, body}, sound: 'snako_notification.caf'}}},
    webpush: {headers: {Urgency: 'high', TTL: '300'}},
  });
  const invalidTokens: string[] = [];
  result.responses.forEach((response, index) => {
    if (!response.success && (
      response.error?.code === 'messaging/invalid-registration-token' ||
      response.error?.code === 'messaging/registration-token-not-registered'
    )) invalidTokens.push(tokens[index]);
  });
  if (invalidTokens.length > 0) {
    await userRef.update({fcmTokens: FieldValue.arrayRemove(...invalidTokens)});
  }
  if (result.failureCount > 0) {
    logger.warn('Some order alerts failed', {orderId, userId, failureCount: result.failureCount});
  }
}

async function restoreStoreAfterResponseBan(restaurantId: string, banUntilMillis: number) {
  const ref = db.collection('restaurants').doc(restaurantId);
  await db.runTransaction(async (transaction) => {
    const snapshot = await transaction.get(ref);
    if (!snapshot.exists) return;
    const data = snapshot.data()!;
    const until = data.temporaryClosureUntil as Timestamp | undefined;
    if (!until || until.toMillis() !== banUntilMillis || until.toMillis() > Date.now()) return;
    const reopen = shouldBeOpen({
      isOpen: data.openBeforeTimeoutClosure === true,
      scheduleEnabled: data.scheduleEnabled,
      emergencyClosed: data.emergencyClosed,
      openingHours: data.openingHours,
    }, new Date());
    transaction.update(ref, {
      isOpen: reopen,
      temporaryClosureUntil: FieldValue.delete(),
      temporaryClosureReason: FieldValue.delete(),
      openBeforeTimeoutClosure: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  });
}

async function closeTimedOutOrder(orderId: string) {
  const orderRef = db.collection('orders').doc(orderId);
  const customerNotice = db.collection('notifications').doc(`response-timeout-customer-${orderId}`);
  const storeNotice = db.collection('notifications').doc(`response-timeout-store-${orderId}`);
  const banNotice = db.collection('notifications').doc(`response-timeout-ban-${orderId}`);
  const now = new Date();
  const result = await db.runTransaction(async (transaction) => {
    const orderSnapshot = await transaction.get(orderRef);
    if (!orderSnapshot.exists) return null;
    const order = orderSnapshot.data()!;
    const deadline = order.restaurantResponseDeadlineAt as Timestamp | undefined;
    if (String(order.status ?? '').toLowerCase() !== 'pending' ||
        !deadline || deadline.toMillis() > now.getTime()) return null;

    const restaurantId = typeof order.restaurantId === 'string' ? order.restaurantId : '';
    const restaurantRef = restaurantId ? db.collection('restaurants').doc(restaurantId) : null;
    const restaurantSnapshot = restaurantRef ? await transaction.get(restaurantRef) : null;
    const restaurant = restaurantSnapshot?.data() ?? {};
    const day = algeriaDayKey(now);
    const strikes = restaurantSnapshot?.exists
      ? nextMissedOrderCount(
        restaurant.missedOrderDay as string | undefined,
        Number(restaurant.missedOrderCount ?? 0),
        day,
      )
      : 0;
    const appliesBan = strikes === 3 && restaurantSnapshot?.exists === true;
    const banUntil = appliesBan ? new Date(now.getTime() + 24 * 60 * 60 * 1000) : null;
    const onlinePayment = order.paymentMethod !== 'cash' && order.paymentStatus === 'paid';
    const restaurantName = String(order.restaurantName ?? restaurant.name ?? 'The store');

    transaction.update(orderRef, {
      status: 'cancelled',
      cancelledBy: 'system',
      cancelReason: 'restaurant_no_response',
      cancelledAt: Timestamp.fromDate(now),
      updatedAt: FieldValue.serverTimestamp(),
      ...(onlinePayment ? {refundStatus: 'manual_review_required'} : {}),
    });
    if (restaurantRef && restaurantSnapshot?.exists) {
      transaction.update(restaurantRef, {
        missedOrderDay: day,
        missedOrderCount: strikes,
        ...(appliesBan ? {
          openBeforeTimeoutClosure: restaurant.isOpen === true,
          isOpen: false,
          temporaryClosureUntil: Timestamp.fromDate(banUntil!),
          temporaryClosureReason: 'Closed for 24 hours after three unanswered orders in one day.',
        } : {}),
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    transaction.create(customerNotice, {
      userId: order.customerId,
      title: 'Order cancelled: the store did not respond',
      message: `${restaurantName} did not respond within five minutes, so order #${orderId.slice(0, 8)} was cancelled.` +
        (onlinePayment ? ' Your online payment needs a refund review from Snako support.' : ''),
      type: 'order_timeout', orderId, read: false, isRead: false,
      createdAt: FieldValue.serverTimestamp(),
    });
    if (restaurantId) {
      transaction.create(storeNotice, {
        userId: restaurantId,
        title: 'Missed order response',
        message: `Order #${orderId.slice(0, 8)} was cancelled after five minutes without a response. Missed orders today: ${strikes}/3.`,
        type: 'order_timeout', orderId, read: false, isRead: false,
        createdAt: FieldValue.serverTimestamp(),
      });
      if (appliesBan && banUntil) {
        transaction.create(banNotice, {
          userId: restaurantId,
          title: 'Store closed for 24 hours',
          message: 'Your store missed three order responses today and has been force-closed for 24 hours. You cannot reopen it during this period. Snako will restore its prior open status when the closure expires.',
          type: 'store_response_ban', orderId, read: false, isRead: false,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
    }
    return {restaurantId, strikes, banUntilMillis: banUntil?.getTime() ?? null};
  });
  if (result?.banUntilMillis && result.restaurantId) {
    await enqueueStoreResponseTask(
      orderId,
      {action: 'restore', restaurantId: result.restaurantId, banUntilMillis: result.banUntilMillis},
      new Date(result.banUntilMillis),
      taskIdFor(result.restaurantId, `restore-${result.banUntilMillis}`),
    );
  }
}

export const sendPushForNotification = onDocumentCreated(
  {document: 'notifications/{notificationId}', region: REGION},
  async (event) => {
    const notification = event.data?.data();
    const notificationId = event.params.notificationId as string;
    const userId = notification?.userId;
    if (typeof userId !== 'string' || !userId) return;

    const userRef = db.collection('users').doc(userId);
    const userSnapshot = await userRef.get();
    if (!userSnapshot.exists) return;
    const user = userSnapshot.data()!;
    const tokens = [...new Set([
      ...(Array.isArray(user.fcmTokens) ? user.fcmTokens : []),
      ...(typeof user.fcmToken === 'string' ? [user.fcmToken] : []),
    ].filter((token): token is string => typeof token === 'string' && token.length > 0))];
    if (tokens.length === 0) return;

    const unreadSnapshot = await db.collection('notifications')
      .where('userId', '==', userId).get();
    const unread = unreadSnapshot.docs.filter((doc) => {
      const data = doc.data();
      return data.read !== true && data.isRead !== true;
    }).length;
    const title = String(notification.title ?? 'Snako').slice(0, 120);
    const body = String(notification.message ?? notification.body ?? '').slice(0, 2000);
    const orderId = typeof notification.orderId === 'string' ? notification.orderId : null;
    const isNewOrderAlert = notification.type === 'new_order' && orderId !== null;
    // Optional button: any https link (only admins can send to other users).
    const actionUrl = typeof notification.actionUrl === 'string' &&
      /^https:\/\/\S+$/.test(notification.actionUrl)
      ? notification.actionUrl : null;
    const actionLabel = actionUrl && typeof notification.actionLabel === 'string'
      ? notification.actionLabel.slice(0, 40) : null;
    const data: Record<string, string> = {
      notificationId,
      type: String(notification.type ?? 'general'),
      userId,
      link: actionUrl ?? appUrlForUser(user.userType, notificationId),
      ...(actionLabel ? {actionLabel} : {}),
      unreadCount: String(unread),
      title,
      message: body,
    };
    if (orderId !== null) data.orderId = orderId;
    // Which screen a tap opens (profile reminders): e.g. menu, addresses.
    if (typeof notification.target === 'string' && /^[a-z-]{1,30}$/.test(notification.target)) {
      data.target = notification.target;
    }
    // Offers open the store's page.
    if (typeof notification.restaurantId === 'string' && notification.restaurantId.length <= 128) {
      data.restaurantId = notification.restaurantId;
    }

    // No top-level notification: browsers get data only and the Snako service
    // worker plays the Snako sound; phones use the Snako sound channel.
    const result = await getMessaging().sendEachForMulticast({
      tokens,
      data,
      android: {
        priority: 'high',
        notification: {
          title,
          body,
          channelId: 'snako_notifications_v3',
          sound: 'snako_notification',
          notificationCount: unread,
          ...(isNewOrderAlert ? {tag: `snako-order-${orderId}`} : {}),
        },
      },
      apns: {
        payload: {aps: {alert: {title, body}, sound: 'snako_notification.caf', badge: unread}},
      },
      webpush: {headers: {Urgency: 'high'}},
    });

    const invalidTokens: string[] = [];
    result.responses.forEach((response, index) => {
      if (!response.success && (
        response.error?.code === 'messaging/invalid-registration-token' ||
        response.error?.code === 'messaging/registration-token-not-registered'
      )) invalidTokens.push(tokens[index]);
    });
    if (invalidTokens.length > 0) {
      await userRef.update({fcmTokens: FieldValue.arrayRemove(...invalidTokens)});
    }
    if (result.failureCount > 0) {
      logger.warn('Some notification pushes failed', {notificationId, failureCount: result.failureCount});
    }
  },
);

export const processStoreResponseTask = onTaskDispatched(
  {
    region: REGION,
    retryConfig: {maxAttempts: 5, minBackoffSeconds: 10, maxBackoffSeconds: 60},
    rateLimits: {maxConcurrentDispatches: 100},
  },
  async (request) => {
    const task = request.data as {
      orderId?: string;
      action?: string;
      reminderNumber?: number;
      restaurantId?: string;
      banUntilMillis?: number;
    };
    if (task.action === 'restore') {
      if (typeof task.restaurantId !== 'string' || typeof task.banUntilMillis !== 'number') return;
      await restoreStoreAfterResponseBan(task.restaurantId, task.banUntilMillis);
      return;
    }
    const orderId = task.orderId;
    if (typeof orderId !== 'string' || !orderId) return;
    const orderSnapshot = await db.collection('orders').doc(orderId).get();
    if (!orderSnapshot.exists) return;
    const order = orderSnapshot.data()!;
    if (String(order.status ?? '').toLowerCase() !== 'pending') return;
    const deadline = order.restaurantResponseDeadlineAt as Timestamp | undefined;
    if (!deadline) return;
    const now = Date.now();
    if (now >= deadline.toMillis()) {
      await closeTimedOutOrder(orderId);
      return;
    }
    const restaurantId = typeof order.restaurantId === 'string' ? order.restaurantId : '';
    if (!restaurantId) return;
    const reminderNumber = Number(task.reminderNumber ?? 1);
    await sendOrderAlert(
      restaurantId,
      orderId,
      'Snako order waiting for your response',
      `Order #${orderId.slice(0, 8)} is still waiting. Accept or cancel it in Snako.`,
      true,
    );
    const startedAt = (order.restaurantResponseStartedAt as Timestamp | undefined)?.toMillis();
    if (!startedAt) return;
    const nextTask = nextStoreResponseTask(startedAt, reminderNumber);
    const nextDueAt = new Date(nextTask.scheduleAtMillis);
    await enqueueStoreResponseTask(
      orderId,
      {action: nextTask.action, reminderNumber: nextTask.reminderNumber},
      nextDueAt,
      taskIdFor(orderId, `${nextTask.action}-${nextTask.reminderNumber}`),
    );
  },
);

// Backup in case the one-shot 24-hour Cloud Task cannot be enqueued or delivered.
export const restoreExpiredStoreResponseClosures = onSchedule(
  {schedule: 'every 1 minutes', timeZone: 'Africa/Algiers', region: REGION},
  async () => {
    const expired = await db.collection('restaurants')
      .where('temporaryClosureUntil', '<=', Timestamp.now())
      .get();
    await Promise.all(expired.docs.map(async (restaurant) => {
      try {
        await restoreStoreAfterResponseBan(
          restaurant.id,
          (restaurant.get('temporaryClosureUntil') as Timestamp).toMillis(),
        );
      } catch (error) {
        logger.error('Could not restore store after response closure', {
          restaurantId: restaurant.id,
          error,
        });
      }
    }));
  },
);

export const notifyOrderChanges = onDocumentUpdated(
  {document: 'orders/{orderId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    const orderId = event.params.orderId as string;
    const recipients = new Set<string>();
    const oldStatus = String(before.status ?? '').toLowerCase();
    const newStatus = String(after.status ?? '').toLowerCase();
    const driverChanged = before.driverId !== after.driverId;
    const pendingDriverChanged = before.pendingDriverId !== after.pendingDriverId;
    if (newStatus === 'cancelled' && after.cancelReason === 'restaurant_no_response') return;
    if (oldStatus !== newStatus && typeof after.customerId === 'string') recipients.add(after.customerId);
    const assignedDriverId = typeof after.driverId === 'string' && after.driverId
      ? after.driverId
      : typeof after.pendingDriverId === 'string' && after.pendingDriverId
        ? after.pendingDriverId
        : null;
    if ((driverChanged || pendingDriverChanged) && assignedDriverId) recipients.add(assignedDriverId);
    if (recipients.size === 0) return;

    const friendlyStatus: Record<string, string> = {
      confirmed: 'confirmed', preparing: 'being prepared', ready: 'ready',
      pickedup: 'picked up', picked_up: 'picked up', delivered: 'delivered',
      cancelled: 'cancelled', canceled: 'cancelled',
    };
    const title = (driverChanged || pendingDriverChanged) && assignedDriverId
      ? 'New delivery assignment'
      : 'Order update';
    const body = (driverChanged || pendingDriverChanged) && assignedDriverId
      ? `You have been assigned delivery ${orderId}.`
      : `Your order is ${friendlyStatus[newStatus] ?? newStatus}.`;
    const batch = db.batch();
    for (const userId of recipients) {
      const ref = db.collection('notifications').doc();
      batch.set(ref, {
        userId, title, message: body, body, type: 'order_update', orderId,
        read: false, isRead: false, createdAt: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  },
);

export const notifyRestaurantOfNewOrder = onDocumentCreated(
  {document: 'orders/{orderId}', region: REGION},
  async (event) => {
    const order = event.data?.data();
    const restaurantId = order?.restaurantId;
    if (typeof restaurantId !== 'string' || !restaurantId) return;
    const orderId = event.params.orderId as string;
    const orderRef = db.collection('orders').doc(orderId);
    const startedAt = Timestamp.now();
    const deadline = Timestamp.fromMillis(startedAt.toMillis() + 5 * 60_000);
    await db.runTransaction(async (transaction) => {
      const snapshot = await transaction.get(orderRef);
      if (!snapshot.exists || String(snapshot.get('status') ?? '').toLowerCase() !== 'pending') return;
      if (!snapshot.get('restaurantResponseDeadlineAt')) {
        transaction.update(orderRef, {
          restaurantResponseStartedAt: startedAt,
          restaurantResponseDeadlineAt: deadline,
        });
      }
    });
    const current = await orderRef.get();
    if (!current.exists || String(current.get('status') ?? '').toLowerCase() !== 'pending') return;
    const actualStart = current.get('restaurantResponseStartedAt') as Timestamp | undefined;
    const actualDeadline = current.get('restaurantResponseDeadlineAt') as Timestamp | undefined;
    if (!actualStart || !actualDeadline) return;
    const notificationRef = db.collection('notifications').doc(`new-order-${orderId}`);
    try {
      await notificationRef.create({
      userId: restaurantId,
      title: 'New order received',
      message: `A new order #${orderId.slice(0, 8)} is waiting. Please accept or cancel it within five minutes.`,
      body: `A new order #${orderId.slice(0, 8)} is waiting. Please accept or cancel it within five minutes.`,
      type: 'new_order',
      orderId,
      read: false,
      isRead: false,
      createdAt: FieldValue.serverTimestamp(),
      });
    } catch (error) {
      const code = (error as {code?: string}).code ?? '';
      if (!code.includes('already-exists') && !code.includes('ALREADY_EXISTS')) throw error;
    }
    const firstTask = nextStoreResponseTask(actualStart.toMillis(), 0);
    await enqueueStoreResponseTask(
      orderId,
      {action: firstTask.action, reminderNumber: firstTask.reminderNumber},
      new Date(firstTask.scheduleAtMillis),
      taskIdFor(orderId, 'remind-1'),
    );
  },
);

export const updateNotificationBadgeOnRead = onDocumentUpdated(
  {document: 'notifications/{notificationId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;
    const wasRead = before.read === true || before.isRead === true;
    const isRead = after.read === true || after.isRead === true;
    if (wasRead || !isRead || typeof after.userId !== 'string') return;

    const openedAt = Date.parse(event.time);
    if (!Number.isNaN(openedAt)) {
      await event.data!.after.ref.update({
        deleteAfter: Timestamp.fromMillis(openedAt + 5 * 60 * 60 * 1000),
      });
    }

    const userSnapshot = await db.collection('users').doc(after.userId).get();
    if (!userSnapshot.exists) return;
    const user = userSnapshot.data()!;
    const platforms = user.fcmTokenPlatforms ?? {};
    const iosTokens = [...new Set([
      ...(Array.isArray(user.fcmTokens) ? user.fcmTokens : []),
      ...(typeof user.fcmToken === 'string' ? [user.fcmToken] : []),
    ].filter((token): token is string =>
      typeof token === 'string' && token.length > 0 &&
      String(platforms[token] ?? '').toLowerCase() === 'ios'))];
    if (iosTokens.length === 0) return;

    const unreadSnapshot = await db.collection('notifications')
      .where('userId', '==', after.userId).get();
    const unread = unreadSnapshot.docs.filter((doc) => {
      const data = doc.data();
      return data.read !== true && data.isRead !== true;
    }).length;
    await getMessaging().sendEachForMulticast({
      tokens: iosTokens,
      data: {type: 'badge_update', unreadCount: String(unread)},
      apns: {
        headers: {'apns-push-type': 'background', 'apns-priority': '5'},
        payload: {aps: {badge: unread, contentAvailable: true}},
      },
    });
  },
);

export const scheduleAdminNotificationDeletionOnRead = onDocumentUpdated(
  {document: 'adminNotifications/{notificationId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after || before.read === true || after.read !== true) return;
    const openedAt = Date.parse(event.time);
    if (Number.isNaN(openedAt)) return;
    await event.data!.after.ref.update({
      deleteAfter: Timestamp.fromMillis(openedAt + 5 * 60 * 60 * 1000),
    });
  },
);

export const purgeReadNotifications = onSchedule(
  {schedule: 'every 5 minutes', region: REGION},
  async () => {
    const cutoff = Timestamp.now();
    for (const collectionName of ['notifications', 'adminNotifications']) {
      while (true) {
        const expired = await db.collection(collectionName)
          .where('deleteAfter', '<=', cutoff).limit(450).get();
        if (expired.empty) break;
        const batch = db.batch();
        expired.docs.forEach((notification) => batch.delete(notification.ref));
        await batch.commit();
        if (expired.size < 450) break;
      }
    }
  },
);

export const purgeExpiredAccounts = onSchedule({schedule: 'every day 03:15', timeZone: 'Africa/Algiers', region: REGION}, async () => {
  const expired = await db.collection('users').where('deletionDate', '<=', Timestamp.now()).get();
  // Same clean-up as the admin panel's "Delete now".
  for (const doc of expired.docs) await purgeAccount(doc.id, doc.data());
});

export const publicShareLanding = onRequest(
  {region: REGION},
  async (request, response) => {
    const type = queryString(request.query.type);
    const driverId = queryString(request.query.driverId);
    const restaurantId = queryString(request.query.restaurantId);
    const menuItemId = queryString(request.query.menuItemId);
    const parameters = new URLSearchParams();
    let title = 'Discover Snako';
    let description = 'Discover restaurants, dishes, and delivery on Snako.';
    let imageUrl = `${CUSTOMER_HOST}/icons/Icon-512.png`;
    let content = '<h1>Discover Snako</h1><p>Food and delivery, made easy.</p>';

    try {
      if (type === 'driver' && driverId) {
        const snapshot = await db
          .collection('publicDriverProfiles')
          .doc(driverId)
          .get();
        const profile = snapshot.data();
        if (snapshot.exists && profile) {
          title = stringValue(profile.name, 'Snako driver');
          description = [
            stringValue(profile.vehicleType, ''),
            `${numberValue(profile.totalDeliveries)} deliveries on Snako`,
          ]
            .filter(Boolean)
            .join(' · ');
          imageUrl = httpsImage(profile.profileImageUrl, imageUrl);
          content =
            `<img class="hero" src="${escapeHtml(imageUrl)}" alt="">` +
            `<h1>${escapeHtml(title)}</h1>` +
            `<p>Verified Snako driver · ${escapeHtml(description)}</p>`;
          parameters.set('type', 'driver');
          parameters.set('driverId', driverId);
        }
      } else if (type === 'restaurant' && restaurantId) {
        const [restaurantSnapshot, menuSnapshot] = await Promise.all([
          db.collection('publicRestaurantProfiles').doc(restaurantId).get(),
          db
            .collection('publicMenuItems')
            .where('restaurantId', '==', restaurantId)
            .limit(100)
            .get(),
        ]);
        const restaurant = restaurantSnapshot.data();
        if (restaurantSnapshot.exists && restaurant) {
          title = stringValue(restaurant.name, 'Restaurant');
          description =
            stringValue(restaurant.description, '') ||
            stringValue(restaurant.address, 'Discover this restaurant on Snako.');
          imageUrl = httpsImage(restaurant.imageUrl, imageUrl);
          parameters.set('type', 'restaurant');
          parameters.set('restaurantId', restaurantId);
          const menu = menuSnapshot.docs
            .map((document) => {
              const item = document.data();
              const dishUrl = `${CUSTOMER_HOST}/share?${new URLSearchParams({
                type: 'dish',
                restaurantId,
                menuItemId: document.id,
              })}`;
              const dishImage = httpsImage(item.imageUrl, imageUrl);
              return (
                `<a class="card" href="${escapeHtml(dishUrl)}">` +
                `<img src="${escapeHtml(dishImage)}" alt="">` +
                `<span><strong>${escapeHtml(stringValue(item.name, 'Dish'))}</strong><br>` +
                `<span class="muted">${escapeHtml(stringValue(item.description, ''))}</span></span></a>`
              );
            })
            .join('');
          content =
            `<img class="hero" src="${escapeHtml(imageUrl)}" alt="">` +
            `<h1>${escapeHtml(title)}</h1><p>${escapeHtml(description)}</p>` +
            `<h2>Menu</h2>${menu || '<p>Menu coming soon.</p>'}`;
        }
      } else if (type === 'dish' && restaurantId && menuItemId) {
        const [itemSnapshot, restaurantSnapshot] = await Promise.all([
          db.collection('publicMenuItems').doc(menuItemId).get(),
          db.collection('publicRestaurantProfiles').doc(restaurantId).get(),
        ]);
        const item = itemSnapshot.data();
        const restaurant = restaurantSnapshot.data();
        if (
          itemSnapshot.exists &&
          restaurantSnapshot.exists &&
          item &&
          restaurant &&
          item.restaurantId === restaurantId
        ) {
          title = stringValue(item.name, 'Dish');
          const restaurantName = stringValue(restaurant.name, 'Restaurant');
          description =
            stringValue(item.description, '') ||
            `${title} from ${restaurantName} on Snako.`;
          imageUrl = httpsImage(item.imageUrl, imageUrl);
          parameters.set('type', 'dish');
          parameters.set('restaurantId', restaurantId);
          parameters.set('menuItemId', menuItemId);
          content =
            `<img class="hero" src="${escapeHtml(imageUrl)}" alt="">` +
            `<h1>${escapeHtml(title)}</h1><p>${escapeHtml(description)}</p>` +
            `<p>${escapeHtml(restaurantName)} · ${numberValue(item.price)} DZD</p>` +
            (!item.isAvailable ? '<p>Currently unavailable</p>' : '');
        }
      }
    } catch (error) {
      logger.error('Failed to render public share landing page', {
        type,
        error,
      });
      response.status(500).send('Unable to load this Snako page right now.');
      return;
    }

    if (parameters.size === 0) {
      response.status(404).send('This Snako page is unavailable.');
      return;
    }

    const canonicalUrl = `${CUSTOMER_HOST}/share?${parameters.toString()}`;
    const appUrl = `${CUSTOMER_HOST}/share-view?${parameters.toString()}`;
    response
      .set('Cache-Control', 'public, max-age=60, s-maxage=300')
      .set('X-Content-Type-Options', 'nosniff')
      .set('Referrer-Policy', 'strict-origin-when-cross-origin')
      .type('html')
      .send(
        renderPublicSharePage({
          title,
          description,
          imageUrl,
          canonicalUrl,
          appUrl,
          content,
        }),
      );
  },
);

function queryString(value: unknown): string | null {
  return typeof value === 'string' && value.trim() ? value.trim() : null;
}

function stringValue(value: unknown, fallback: string): string {
  return typeof value === 'string' && value.trim() ? value.trim() : fallback;
}

function numberValue(value: unknown): number {
  return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

function httpsImage(value: unknown, fallback: string): string {
  if (typeof value !== 'string') return fallback;
  try {
    const url = new URL(value);
    return url.protocol === 'https:' && !url.username && !url.password
      ? url.toString()
      : fallback;
  } catch {
    return fallback;
  }
}

export const publishPublicDriverProfile = onDocumentWritten(
  {document: 'drivers/{driverId}', region: REGION},
  async (event) => {
    const profileRef = db
      .collection('publicDriverProfiles')
      .doc(event.params.driverId);
    const driver = event.data?.after.exists ? event.data.after.data() : undefined;
    const userSnapshot = await db
      .collection('users')
      .doc(event.params.driverId)
      .get();
    const profile =
      driver &&
      userSnapshot.exists &&
      isEligiblePublicAccount(userSnapshot.data() ?? {}, 'driver') &&
      toPublicDriverProfile(event.params.driverId, driver);

    if (profile) {
      await profileRef.set({
        ...profile,
        updatedAt: FieldValue.serverTimestamp(),
      });
    } else {
      await profileRef.delete();
    }
  },
);

export const publishPublicRestaurantProfile = onDocumentWritten(
  {document: 'restaurants/{restaurantId}', region: REGION},
  async (event) => {
    const profileRef = db
      .collection('publicRestaurantProfiles')
      .doc(event.params.restaurantId);
    const restaurant = event.data?.after.exists
      ? event.data.after.data()
      : undefined;
    const userSnapshot = await db
      .collection('users')
      .doc(event.params.restaurantId)
      .get();
    const profile =
      restaurant &&
      userSnapshot.exists &&
      isEligiblePublicAccount(userSnapshot.data() ?? {}, 'restaurant') &&
      toPublicRestaurantProfile(event.params.restaurantId, restaurant);

    if (profile) {
      await profileRef.set({
        ...profile,
        updatedAt: FieldValue.serverTimestamp(),
      });
    } else {
      await profileRef.delete();
    }
  },
);

export const publishPublicMenuItem = onDocumentWritten(
  {document: 'menuItems/{menuItemId}', region: REGION},
  async (event) => {
    const profileRef = db
      .collection('publicMenuItems')
      .doc(event.params.menuItemId);
    const menuItem = event.data?.after.exists ? event.data.after.data() : undefined;
    const restaurantId =
      typeof menuItem?.restaurantId === 'string' ? menuItem.restaurantId : null;
    const userSnapshot = restaurantId
      ? await db.collection('users').doc(restaurantId).get()
      : null;
    const profile =
      menuItem &&
      userSnapshot?.exists &&
      isEligiblePublicAccount(userSnapshot.data() ?? {}, 'restaurant') &&
      toPublicMenuItem(event.params.menuItemId, menuItem);

    if (profile) {
      await profileRef.set({
        ...profile,
        updatedAt: FieldValue.serverTimestamp(),
      });
    } else {
      await profileRef.delete();
    }
  },
);

export const syncPublicProfilesOnAccountChange = onDocumentWritten(
  {document: 'users/{userId}', region: REGION},
  async (event) => {
    const previousUser = event.data?.before.exists
      ? event.data.before.data()
      : undefined;
    const user = event.data?.after.exists ? event.data.after.data() : undefined;
    const userId = event.params.userId;
    const userType = user?.userType ?? previousUser?.userType;

    if (userType === 'driver') {
      const wasEligible =
        previousUser && isEligiblePublicAccount(previousUser, 'driver');
      const isEligible = user && isEligiblePublicAccount(user, 'driver');
      if (wasEligible === Boolean(isEligible)) return;
      if (!isEligible) {
        await db.collection('publicDriverProfiles').doc(userId).delete();
        return;
      }

      const driverSnapshot = await db.collection('drivers').doc(userId).get();
      const profile =
        driverSnapshot.exists &&
        toPublicDriverProfile(userId, driverSnapshot.data() ?? {});
      const profileRef = db.collection('publicDriverProfiles').doc(userId);
      if (profile) {
        await profileRef.set({
          ...profile,
          updatedAt: FieldValue.serverTimestamp(),
        });
      } else {
        await profileRef.delete();
      }
      return;
    }

    if (userType === 'restaurant') {
      const wasEligible =
        previousUser && isEligiblePublicAccount(previousUser, 'restaurant');
      const isEligible = user && isEligiblePublicAccount(user, 'restaurant');
      if (wasEligible === Boolean(isEligible)) return;
      if (isEligible) {
        await syncPublicRestaurantProfiles(userId);
        return;
      }

      await Promise.all([
        db.collection('publicRestaurantProfiles').doc(userId).delete(),
        deletePublicMenuItems(userId),
      ]);
      return;
    }
  },
);

export const refreshMyPublicShareProfiles = onCall(
  {region: REGION},
  async (request) => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError('unauthenticated', 'Sign in to publish your profile.');
    }

    const userSnapshot = await db.collection('users').doc(uid).get();
    const userType = userSnapshot.get('userType');

    if (userType === 'driver') {
      if (!isEligiblePublicAccount(userSnapshot.data() ?? {}, 'driver')) {
        throw new HttpsError(
          'failed-precondition',
          'An approved driver profile is required before it can be shared.',
        );
      }
      const driverSnapshot = await db.collection('drivers').doc(uid).get();
      const profile =
        driverSnapshot.exists &&
        toPublicDriverProfile(uid, driverSnapshot.data() ?? {});
      if (!profile) {
        throw new HttpsError(
          'failed-precondition',
          'An approved driver profile is required before it can be shared.',
        );
      }
      await db.collection('publicDriverProfiles').doc(uid).set({
        ...profile,
        updatedAt: FieldValue.serverTimestamp(),
      });
      return {published: true};
    }

    if (userType === 'restaurant') {
      if (!isEligiblePublicAccount(userSnapshot.data() ?? {}, 'restaurant')) {
        throw new HttpsError(
          'failed-precondition',
          'An approved restaurant profile is required before it can be shared.',
        );
      }
      await syncPublicRestaurantProfiles(uid);
      return {published: true};
    }

    throw new HttpsError(
      'permission-denied',
      'Only driver and restaurant profiles can be shared this way.',
    );
  },
);

async function syncPublicRestaurantProfiles(restaurantId: string) {
  const [restaurantSnapshot, menuSnapshot] = await Promise.all([
    db.collection('restaurants').doc(restaurantId).get(),
    db.collection('menuItems').where('restaurantId', '==', restaurantId).get(),
  ]);
  const restaurantProfile =
    restaurantSnapshot.exists &&
    toPublicRestaurantProfile(restaurantId, restaurantSnapshot.data() ?? {});

  if (!restaurantProfile) {
    await db.collection('publicRestaurantProfiles').doc(restaurantId).delete();
    await deletePublicMenuItems(restaurantId);
    return;
  }

  await db.collection('publicRestaurantProfiles').doc(restaurantId).set({
    ...restaurantProfile,
    updatedAt: FieldValue.serverTimestamp(),
  });

  for (let offset = 0; offset < menuSnapshot.docs.length; offset += 450) {
    const batch = db.batch();
    for (const menuDocument of menuSnapshot.docs.slice(offset, offset + 450)) {
      const profile = toPublicMenuItem(menuDocument.id, menuDocument.data());
      if (!profile) continue;
      batch.set(db.collection('publicMenuItems').doc(menuDocument.id), {
        ...profile,
        updatedAt: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }
}

async function deletePublicMenuItems(restaurantId: string) {
  const snapshot = await db
    .collection('publicMenuItems')
    .where('restaurantId', '==', restaurantId)
    .get();
  for (let offset = 0; offset < snapshot.docs.length; offset += 450) {
    const batch = db.batch();
    for (const document of snapshot.docs.slice(offset, offset + 450)) {
      batch.delete(document.ref);
    }
    await batch.commit();
  }
}

export const joinAffiliateProgram = onCall({region: REGION}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Sign in to join the affiliate program.');
  }

  const memberRef = db.collection('affiliateMembers').doc(uid);
  const userRef = db.collection('users').doc(uid);
  const configRef = db.collection('affiliateProgramConfig').doc('main');

  return db.runTransaction(async (transaction) => {
    const [userSnapshot, memberSnapshot, configSnapshot] = await Promise.all([
      transaction.get(userRef),
      transaction.get(memberRef),
      transaction.get(configRef),
    ]);

    if (!userSnapshot.exists) {
      throw new HttpsError('failed-precondition', 'Complete your account first.');
    }
    const userType = userSnapshot.get('userType');
    if (userType !== 'customer' && userType !== 'driver') {
      throw new HttpsError(
        'failed-precondition',
        'Only customer and driver accounts can join the affiliate program.',
      );
    }
    if (memberSnapshot.exists) {
      return {
        referralCode: uid,
        memberNumber: memberSnapshot.get('memberNumber'),
      };
    }

    const enrolledCount = Number(configSnapshot.get('enrolledCount') ?? 0);
    if (enrolledCount >= AFFILIATE_LIMIT) {
      throw new HttpsError(
        'resource-exhausted',
        'The first 1,000 affiliate places have been filled.',
      );
    }

    const memberNumber = enrolledCount + 1;
    transaction.set(
      configRef,
      {
        enrolledCount: memberNumber,
        enrollmentLimit: AFFILIATE_LIMIT,
        updatedAt: FieldValue.serverTimestamp(),
      },
      {merge: true},
    );
    transaction.create(memberRef, {
      referralCode: uid,
      memberNumber,
      userType,
      status: 'active',
      pendingRegistrations: 0,
      approvedRegistrations: 0,
      approvedRestaurants: 0,
      approvedDrivers: 0,
      enrolledAt: FieldValue.serverTimestamp(),
    });

    return {referralCode: uid, memberNumber};
  });
});

export const recordAffiliateRegistration = onDocumentCreated(
  {document: 'users/{userId}', region: REGION},
  async (event) => {
    const userId = event.params.userId;
    const userData = event.data?.data();
    if (!userData) return;
    const referralCode = userData.referralCode;
    const referredType = userData.userType;
    if (
      typeof referralCode !== 'string' ||
      !REFERRAL_ELIGIBLE_TYPES.has(referredType) ||
      referralCode === userId
    ) {
      return;
    }

    const memberRef = db.collection('affiliateMembers').doc(referralCode);
    const referralRef = db.collection('affiliateReferrals').doc(userId);
    const userRef = db.collection('users').doc(userId);
    await db.runTransaction(async (transaction) => {
      const [memberSnapshot, referralSnapshot, currentUserSnapshot] =
        await Promise.all([
        transaction.get(memberRef),
        transaction.get(referralRef),
        transaction.get(userRef),
      ]);
      if (
        referralSnapshot.exists ||
        !memberSnapshot.exists ||
        !currentUserSnapshot.exists ||
        memberSnapshot.get('status') !== 'active'
      ) {
        return;
      }

      const currentUser = currentUserSnapshot.data();
      if (!currentUser) return;
      const approved = currentUser.isApproved === true;
      const rejected = currentUser.rejected === true;
      const status = approved ? 'approved' : rejected ? 'rejected' : 'pending';
      transaction.create(referralRef, {
        affiliateUid: referralCode,
        referredUserId: userId,
        referredType,
        status,
        registeredAt: userData.createdAt ?? FieldValue.serverTimestamp(),
        ...(approved ? {approvedAt: FieldValue.serverTimestamp()} : {}),
        ...(rejected ? {rejectedAt: FieldValue.serverTimestamp()} : {}),
      });

      const changes: Record<string, FirebaseFirestore.FieldValue> = {};
      if (approved) {
        changes.approvedRegistrations = FieldValue.increment(1);
        changes[
          referredType === 'restaurant'
            ? 'approvedRestaurants'
            : 'approvedDrivers'
        ] = FieldValue.increment(1);
      } else if (!rejected) {
        changes.pendingRegistrations = FieldValue.increment(1);
      }
      if (Object.keys(changes).length > 0) transaction.update(memberRef, changes);
    });
  },
);

export const countApprovedAffiliateRegistration = onDocumentUpdated(
  {document: 'users/{userId}', region: REGION},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (
      !before ||
      !after ||
      before.isApproved === true
    ) {
      return;
    }

    const becameApproved = after.isApproved === true;
    const becameRejected =
      before.rejected !== true &&
      after.rejected === true &&
      after.isApproved !== true;
    if (!becameApproved && !becameRejected) return;

    const referralRef = db.collection('affiliateReferrals').doc(event.params.userId);
    await db.runTransaction(async (transaction) => {
      const referralSnapshot = await transaction.get(referralRef);
      if (!referralSnapshot.exists) {
        return;
      }

      const currentStatus = referralSnapshot.get('status');
      if (becameApproved && currentStatus !== 'pending' && currentStatus !== 'rejected') {
        return;
      }
      if (becameRejected && currentStatus !== 'pending') return;

      const affiliateUid = referralSnapshot.get('affiliateUid') as string;
      const referredType = referralSnapshot.get('referredType') as string;
      const memberRef = db.collection('affiliateMembers').doc(affiliateUid);
      const memberSnapshot = await transaction.get(memberRef);
      if (!memberSnapshot.exists) return;

      const pending = Number(memberSnapshot.get('pendingRegistrations') ?? 0);
      const changes: Record<string, FirebaseFirestore.FieldValue | number> = {};
      if (currentStatus === 'pending') {
        changes.pendingRegistrations = Math.max(0, pending - 1);
      }
      if (becameApproved) {
        changes.approvedRegistrations = FieldValue.increment(1);
        changes[
          referredType === 'restaurant'
            ? 'approvedRestaurants'
            : 'approvedDrivers'
        ] = FieldValue.increment(1);
      }
      transaction.update(referralRef, {
        status: becameApproved ? 'approved' : 'rejected',
        ...(becameApproved ? {approvedAt: FieldValue.serverTimestamp()} : {}),
        ...(becameRejected ? {rejectedAt: FieldValue.serverTimestamp()} : {}),
      });
      transaction.update(memberRef, changes);
    });
  },
);

export const evaluateAffiliateLaunchCondition = onSchedule(
  {
    schedule: '10 0 * * *',
    timeZone: 'Africa/Algiers',
    region: REGION,
  },
  async () => {
    const day = algeriaDateKey(new Date(Date.now() - 24 * 60 * 60 * 1000));
    const month = day.slice(0, 7);
    const dayStart = algeriaDayStart(day);
    const dayEnd = new Date(dayStart.getTime() + 24 * 60 * 60 * 1000);

    const [restaurantsSnapshot, ordersSnapshot] = await Promise.all([
      db
        .collection('users')
        .where('userType', '==', 'restaurant')
        .where('isApproved', '==', true)
        .where('isActive', '==', true)
        .get(),
      db
        .collection('orders')
        .where('status', '==', 'delivered')
        .where('actualDeliveryTime', '>=', Timestamp.fromDate(dayStart))
        .where('actualDeliveryTime', '<', Timestamp.fromDate(dayEnd))
        .get(),
    ]);
    const approvedRestaurantIds = new Set(
      restaurantsSnapshot.docs.map((document) => document.id),
    );
    const ordersByRestaurant = new Map<string, number>();
    for (const order of ordersSnapshot.docs) {
      const restaurantId = order.get('restaurantId');
      if (approvedRestaurantIds.has(restaurantId)) {
        ordersByRestaurant.set(
          restaurantId,
          (ordersByRestaurant.get(restaurantId) ?? 0) + 1,
        );
      }
    }

    const qualifyingRestaurantCount = [...ordersByRestaurant.values()].filter(
      (count) => count >= 10,
    ).length;
    const qualifies = isQualifyingRestaurantDay(
      approvedRestaurantIds.size,
      ordersByRestaurant,
    );
    const dailyRef = db.collection('affiliateProgramDailyMetrics').doc(day);
    const monthRef = db.collection('affiliateProgramMonthlyMetrics').doc(month);
    const alertRef = db.collection('adminNotifications').doc(
      `affiliate-launch-condition-${month}`,
    );

    await db.runTransaction(async (transaction) => {
      const [dailySnapshot, monthSnapshot, alertSnapshot] = await Promise.all([
        transaction.get(dailyRef),
        transaction.get(monthRef),
        transaction.get(alertRef),
      ]);
      if (dailySnapshot.exists) return;

      const qualifyingDays = (monthSnapshot.get('qualifyingDays') ?? []) as string[];
      const nextDays = qualifies
        ? [...new Set([...qualifyingDays, day])]
        : qualifyingDays;
      transaction.create(dailyRef, {
        day,
        approvedRestaurantCount: approvedRestaurantIds.size,
        qualifyingRestaurantCount,
        qualifies,
        evaluatedAt: FieldValue.serverTimestamp(),
      });
      transaction.set(
        monthRef,
        {
          qualifyingDays: nextDays,
          updatedAt: FieldValue.serverTimestamp(),
        },
        {merge: true},
      );

      if (
        shouldNotifyAdmin(qualifyingDays, day, qualifies) &&
        !alertSnapshot.exists
      ) {
        transaction.create(alertRef, {
          type: 'affiliate_launch_condition_reached',
          month,
          qualifyingDays: nextDays,
          message:
            `The restaurant activity target was met on seven days in ${month}. ` +
            'Review whether to launch paid subscriptions and affiliate commissions.',
          read: false,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
    });

    logger.info('Evaluated affiliate launch condition', {
      day,
      approvedRestaurantCount: approvedRestaurantIds.size,
      qualifyingRestaurantCount,
      qualifies,
    });
  },
);

function algeriaDateKey(date: Date) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Africa/Algiers',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const values = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${values.year}-${values.month}-${values.day}`;
}

function algeriaDayStart(day: string) {
  const [year, month, date] = day.split('-').map(Number);
  // Algeria uses UTC+1 year-round, so local midnight is 23:00 UTC on the prior day.
  return new Date(Date.UTC(year, month - 1, date) - 60 * 60 * 1000);
}

export {
  applyDriverWorkHours,
  applyOpeningHours,
  checkNewOrder,
  confirmOrderHandover,
  createDriverJob,
  getHandoverCode,
  handoverPage,
  syncTrackingWatchers,
} from './handover';

export {
  autoApproveNewAccount,
  checkIdentityBanned,
  notifyAccountBlockChange,
  resubmitAccountInfo,
} from './account_review';

export {recordDevice} from './devices';
export {broadcastOrderToDrivers} from './driver_broadcast';
export {
  adminResetOwnerPin,
  adminSetOwnerMode,
  closeOwnerSession,
  openOwnerSession,
  setOwnerPin,
} from './owner_mode';
export {
  adminOpenPartnerAccount,
  adminSetCashierMode,
  confirmPartnerSetup,
  finishPartnerSetup,
} from './partner_setup';

export {
  getGuestDevicesSummary,
  registerGuestDevice,
  sendGuestNotification,
  sendGuestReminders,
  updateGuestReminderSettings,
} from './guest_reminders';

export {
  getProfileRemindersSummary,
  sendProfileReminders,
  sendProfileRemindersNow,
  updateProfileReminderSettings,
} from './profile_reminders';

export {
  deleteAccountNow,
  getAdminAnalytics,
  getAffiliateOverview,
  submitFeedback,
  trackOrderEvents,
  updateFeedback,
} from './admin_dashboard';

export {
  announceNewOffer,
  announceStartedOffers,
  setOrderSpecialPrice,
  submitCancellationReason,
} from './order_extras';
export {
  priceNewOrder,
  quoteDelivery,
  refreshDeliveryEtas,
  trackOrderDelivery,
} from './delivery_pricing';
export {
  adminHideRating,
  replyToRating,
  reportRating,
  submitRating,
  syncRating,
} from './ratings';
