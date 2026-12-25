// Tester sign-up from the /links page.
//
// A visitor picks an app (customer, driver, partner), enters an email and the
// page posts here. We record the sign-up, then:
//  - iPhone/iPad: add the email to the app's external TestFlight group through
//    the App Store Connect API. Apple emails the invite; we send the visitor to
//    the TestFlight public link (or the TestFlight app) right away.
//  - Android: Google Play closed tests only accept Google Groups as tester
//    lists, and a free Google Group cannot be joined through an API. So we send
//    the visitor to the group's join page; the group's welcome message carries
//    the Play opt-in link.
//
// What is switched on lives in Firestore `config/tester_program` (server
// only), so links and group ids can change without a redeploy:
// {
//   customer: {ios: {enabled, betaGroupId, publicLink}, android: {enabled, groupUrl, optInUrl}},
//   driver: {...}, partner: {...}
// }

import {createHash, createPrivateKey, sign} from 'node:crypto';

export const APP_KEYS = ['customer', 'driver', 'partner'] as const;
export type AppKey = (typeof APP_KEYS)[number];
export const PLATFORMS = ['ios', 'android'] as const;
export type Platform = (typeof PLATFORMS)[number];

export const PACKAGES: Record<AppKey, string> = {
  customer: 'com.snako.customer',
  driver: 'com.snako.driver',
  partner: 'com.snako.partner',
};

// The TestFlight app on the App Store, for when there is no public link.
export const TESTFLIGHT_APP = 'https://apps.apple.com/app/testflight/id899247664';

export interface IosConfig {enabled?: boolean; betaGroupId?: string; publicLink?: string}
export interface AndroidConfig {enabled?: boolean; groupUrl?: string; optInUrl?: string}
export interface AppConfig {ios?: IosConfig; android?: AndroidConfig}
export type ProgramConfig = Partial<Record<AppKey, AppConfig>>;

export interface SignupInput {email: string; app: AppKey; platform: Platform; lang: 'ar' | 'en'}

const EMAIL = /^[^\s@<>()[\]\\,;:"]{1,64}@[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+$/;

export function normalizeEmail(raw: unknown): string | null {
  if (typeof raw !== 'string') return null;
  const email = raw.trim().toLowerCase();
  if (email.length > 254 || !EMAIL.test(email)) return null;
  const tld = email.slice(email.lastIndexOf('.') + 1);
  if (tld.length < 2 || /^\d+$/.test(tld)) return null;
  return email;
}

export function parseSignup(body: unknown): SignupInput | {error: string} {
  const b = (body && typeof body === 'object' ? body : {}) as Record<string, unknown>;
  const email = normalizeEmail(b.email);
  if (!email) return {error: 'bad_email'};
  if (!APP_KEYS.includes(b.app as AppKey)) return {error: 'bad_app'};
  if (!PLATFORMS.includes(b.platform as Platform)) return {error: 'bad_platform'};
  return {email, app: b.app as AppKey, platform: b.platform as Platform, lang: b.lang === 'en' ? 'en' : 'ar'};
}

// One document per email, app and platform: a repeat sign-up updates it.
export function signupId(input: Pick<SignupInput, 'email' | 'app' | 'platform'>): string {
  const hash = createHash('sha256').update(input.email).digest('hex').slice(0, 32);
  return `${input.app}_${input.platform}_${hash}`;
}

export function isHttpsUrl(value: unknown): value is string {
  if (typeof value !== 'string') return false;
  try {
    return new URL(value).protocol === 'https:';
  } catch {
    return false;
  }
}

export interface Plan {
  // Whether the store side is ready for this app and platform.
  enabled: boolean;
  // Add the email to this TestFlight group (iOS only).
  betaGroupId: string | null;
  // Where the page sends the visitor once we answer.
  redirect: string;
  // What the visitor should expect next (shown while redirecting).
  next: 'testflight_link' | 'testflight_email' | 'join_group' | 'opt_in' | 'not_ready';
}

export function planFor(config: ProgramConfig, app: AppKey, platform: Platform): Plan {
  const entry = config[app] || {};
  if (platform === 'ios') {
    const ios = entry.ios || {};
    const groupId = typeof ios.betaGroupId === 'string' && ios.betaGroupId ? ios.betaGroupId : null;
    if (!ios.enabled || (!groupId && !isHttpsUrl(ios.publicLink))) {
      return {enabled: false, betaGroupId: null, redirect: TESTFLIGHT_APP, next: 'not_ready'};
    }
    if (isHttpsUrl(ios.publicLink)) {
      return {enabled: true, betaGroupId: groupId, redirect: ios.publicLink, next: 'testflight_link'};
    }
    return {enabled: true, betaGroupId: groupId, redirect: TESTFLIGHT_APP, next: 'testflight_email'};
  }
  const android = entry.android || {};
  const optIn = isHttpsUrl(android.optInUrl) ? android.optInUrl :
    `https://play.google.com/apps/testing/${PACKAGES[app]}`;
  if (!android.enabled) {
    return {enabled: false, betaGroupId: null, redirect: optIn, next: 'not_ready'};
  }
  if (isHttpsUrl(android.groupUrl)) {
    return {enabled: true, betaGroupId: null, redirect: android.groupUrl, next: 'join_group'};
  }
  return {enabled: true, betaGroupId: null, redirect: optIn, next: 'opt_in'};
}

// ---- App Store Connect API -------------------------------------------------

export interface AscKey {keyId: string; issuerId: string; p8: string}

function base64url(input: Buffer | string): string {
  return Buffer.from(input).toString('base64url');
}

// ES256 token for the App Store Connect API (valid 15 minutes).
export function ascToken(key: AscKey, nowSeconds = Math.floor(Date.now() / 1000)): string {
  const header = base64url(JSON.stringify({alg: 'ES256', kid: key.keyId, typ: 'JWT'}));
  const payload = base64url(JSON.stringify({
    iss: key.issuerId, iat: nowSeconds, exp: nowSeconds + 900, aud: 'appstoreconnect-v1',
  }));
  const data = `${header}.${payload}`;
  const privateKey = createPrivateKey(key.p8.replace(/\\n/g, '\n'));
  const signature = sign('sha256', Buffer.from(data), {key: privateKey, dsaEncoding: 'ieee-p1363'});
  return `${data}.${base64url(signature)}`;
}

export type Fetch = (url: string, init: {method: string; headers: Record<string, string>; body?: string}) =>
  Promise<{status: number; json: () => Promise<unknown>}>;

const ASC = 'https://api.appstoreconnect.apple.com';

// Adds the email to the TestFlight group. Returns 'added' or 'already'.
// Throws with the API's message on any other answer.
export async function addTestFlightTester(
  fetcher: Fetch, token: string, groupId: string, email: string,
): Promise<'added' | 'already'> {
  const headers = {'Authorization': `Bearer ${token}`, 'Content-Type': 'application/json'};
  const created = await fetcher(`${ASC}/v1/betaTesters`, {
    method: 'POST',
    headers,
    body: JSON.stringify({data: {
      type: 'betaTesters',
      attributes: {email},
      relationships: {betaGroups: {data: [{type: 'betaGroups', id: groupId}]}},
    }}),
  });
  if (created.status === 201) return 'added';
  if (created.status !== 409) throw new Error(`betaTesters ${created.status}: ${await errorText(created)}`);
  // The tester exists (another app or group): find them and add the group.
  const found = await fetcher(
    `${ASC}/v1/betaTesters?filter[email]=${encodeURIComponent(email)}&limit=1`, {method: 'GET', headers});
  const list = (await found.json()) as {data?: {id: string}[]};
  const testerId = list.data?.[0]?.id;
  if (found.status !== 200 || !testerId) throw new Error(`tester lookup ${found.status}`);
  const linked = await fetcher(`${ASC}/v1/betaGroups/${groupId}/relationships/betaTesters`, {
    method: 'POST', headers, body: JSON.stringify({data: [{type: 'betaTesters', id: testerId}]}),
  });
  if (linked.status === 204) return 'already';
  throw new Error(`group link ${linked.status}: ${await errorText(linked)}`);
}

async function errorText(res: {json: () => Promise<unknown>}): Promise<string> {
  try {
    const body = (await res.json()) as {errors?: {detail?: string; title?: string}[]};
    return (body.errors || []).map((e) => e.detail || e.title).join('; ').slice(0, 300) || 'no detail';
  } catch {
    return 'no detail';
  }
}

// Simple per-email limit so the form cannot be used to spam invites.
export const MAX_ATTEMPTS_PER_DAY = 5;
export function overLimit(attempts: number[] | undefined, nowMs: number): boolean {
  const recent = (attempts || []).filter((t) => nowMs - t < 24 * 3600 * 1000);
  return recent.length >= MAX_ATTEMPTS_PER_DAY;
}

// ---- Built-in program settings ---------------------------------------------
// Used when Firestore `config/tester_program` is missing or leaves a field
// out. A Firestore value always wins, so links can still change without a
// redeploy.
const TESTER_GROUP = 'https://groups.google.com/g/snako-testers';

export const DEFAULT_PROGRAM: ProgramConfig = {
  customer: {
    ios: {enabled: true, betaGroupId: '7608f918-e490-4c41-a16f-f0db6d0c8453', publicLink: 'https://testflight.apple.com/join/tJ3FHxvU'},
    android: {enabled: true, groupUrl: TESTER_GROUP},
  },
  driver: {
    ios: {enabled: true, betaGroupId: '57eb0b29-7e6e-4cf1-a3ef-9585ae6e31ed', publicLink: 'https://testflight.apple.com/join/JMQ5gE9s'},
    android: {enabled: true, groupUrl: TESTER_GROUP},
  },
  partner: {
    ios: {enabled: true, betaGroupId: '388a9c4a-6d8a-4f2c-9f70-46e8f85eb2c1', publicLink: 'https://testflight.apple.com/join/2Z9cQwQZ'},
    android: {enabled: true, groupUrl: TESTER_GROUP},
  },
};

// Firestore settings laid over the built-in ones, field by field.
export function mergeProgram(base: ProgramConfig, override: ProgramConfig | undefined): ProgramConfig {
  const out: ProgramConfig = {};
  for (const app of APP_KEYS) {
    const b = base[app] || {};
    const o = (override && typeof override === 'object' ? override[app] : undefined) || {};
    out[app] = {
      ios: {...(b.ios || {}), ...(o.ios || {})},
      android: {...(b.android || {}), ...(o.android || {})},
    };
  }
  return out;
}
