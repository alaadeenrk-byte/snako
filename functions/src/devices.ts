import {FieldValue, getFirestore} from 'firebase-admin/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';

// Which device each account uses (system, app or browser), so the admin
// panel can filter people and send notifications by device.

const REGION = 'europe-west1';
// Looked up on use: the app is initialised in index.ts after imports load.
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});

export const OS_VALUES = ['android', 'ios', 'windows', 'macos', 'linux', 'other'] as const;
export const KIND_VALUES = ['app', 'web'] as const;
const BROWSERS = ['chrome', 'safari', 'firefox', 'edge', 'samsung', 'opera', 'other'] as const;

export interface DeviceInfo {
  kind: typeof KIND_VALUES[number];
  os: typeof OS_VALUES[number];
  browser: string | null;
  homeScreen: boolean;
}

/** Checks what an app sent; anything unknown becomes "other". */
export function cleanDevice(raw: unknown): DeviceInfo | null {
  if (!raw || typeof raw !== 'object') return null;
  const data = raw as Record<string, unknown>;
  const kind = KIND_VALUES.find((value) => value === data.kind);
  if (!kind) return null;
  const os = OS_VALUES.find((value) => value === data.os) ?? 'other';
  const browser = kind === 'web'
    ? (BROWSERS.find((value) => value === data.browser) ?? 'other')
    : null;
  return {kind, os, browser, homeScreen: kind === 'web' && data.homeScreen === true};
}

/** Filter words for a device: its system, app/web, and "homescreen". */
export function tagsFor(device: DeviceInfo): string[] {
  return [device.os, device.kind, ...(device.homeScreen ? ['homescreen'] : [])];
}

/**
 * Filter words for an account. Accounts that have not opened an updated app
 * yet fall back to the push-token platforms saved before (android/ios = app,
 * web = browser with unknown system).
 */
export function accountTags(user: FirebaseFirestore.DocumentData): string[] {
  const tags = new Set<string>(Array.isArray(user.deviceTags) ? user.deviceTags : []);
  for (const platform of Object.values(user.fcmTokenPlatforms ?? {})) {
    const value = String(platform).toLowerCase();
    if (value === 'android' || value === 'ios') {
      tags.add(value);
      tags.add('app');
    } else if (value === 'web') {
      tags.add('web');
    }
  }
  return [...tags];
}

/**
 * True when [tags] fit the admin's filters. [os] is a system or "any";
 * [kind] is "any", "app", "web" or "homescreen".
 */
export function matchesDeviceFilter(tags: string[], os: string, kind: string): boolean {
  if (os !== 'any' && !tags.includes(os)) return false;
  if (kind !== 'any' && !tags.includes(kind)) return false;
  return true;
}

/** Reads and checks the admin's device filters from a request. */
export function deviceFilterFrom(data: Record<string, unknown> | undefined): {os: string; kind: string} {
  const os = String(data?.os ?? 'any');
  const kind = String(data?.kind ?? 'any');
  if (os !== 'any' && !OS_VALUES.includes(os as typeof OS_VALUES[number])) {
    throw new HttpsError('invalid-argument', 'Unknown system.');
  }
  if (!['any', 'app', 'web', 'homescreen'].includes(kind)) {
    throw new HttpsError('invalid-argument', 'Unknown device type.');
  }
  return {os, kind};
}

/** A signed-in app opened: remember the device on the account. */
export const recordDevice = onCall({region: REGION}, async (request) => {
  if (!request.auth) throw new HttpsError('unauthenticated', 'Sign in first.');
  // The admin's browser during a store setup is not the partner's device.
  if (request.auth.token.snakoAdminSession === true) return {recorded: false};
  const device = cleanDevice(request.data?.device);
  if (!device) throw new HttpsError('invalid-argument', 'Unknown device.');
  const deviceKey = String(request.data?.deviceKey ?? '');
  if (!/^[A-Za-z0-9-]{8,64}$/.test(deviceKey)) {
    throw new HttpsError('invalid-argument', 'Invalid device key.');
  }
  const userRef = db.collection('users').doc(request.auth.uid);
  if (!(await userRef.get()).exists) return {recorded: false};
  const seen = {...device, lastSeenAt: FieldValue.serverTimestamp()};
  await userRef.set({
    devices: {[deviceKey]: seen},
    lastDevice: seen,
    deviceTags: FieldValue.arrayUnion(...tagsFor(device)),
  }, {merge: true});
  return {recorded: true};
});
