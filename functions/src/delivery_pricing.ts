import {randomUUID} from 'crypto';

import {FieldPath, FieldValue, getFirestore, GeoPoint, Timestamp} from 'firebase-admin/firestore';
import {defineSecret} from 'firebase-functions/params';
import {onDocumentCreated, onDocumentUpdated} from 'firebase-functions/v2/firestore';
import {HttpsError, onCall} from 'firebase-functions/v2/https';
import {onSchedule} from 'firebase-functions/v2/scheduler';

// Delivery fee and delivery time are set by the system, never typed by the
// store or the driver: Google road distance (Routes API, scooter mode) gives
// the km and minutes, the rules below give the fee. One cart with several
// stores is one driver run and one fee.

const REGION = 'europe-west1';
export const ROUTES_API_KEY = defineSecret('ROUTES_API_KEY');
const db = new Proxy({} as FirebaseFirestore.Firestore, {
  get: (_, key) => Reflect.get(getFirestore(), key).bind(getFirestore()),
});

export interface PricingConfig {
  baseFee: number; // DZD, covers the first includedKm
  includedKm: number;
  perKm: number;
  maxSingleFee: number; // cap for one store
  twoStoresFee: number; // minimum for 2+ stores
  extraStoreFee: number; // 2nd and 3rd store, added to the distance fee
  threeStoresCap: number;
  perStoreAfterThree: number;
  maxFee: number;
  maxStores: number;
  maxDistanceKm: number; // longer runs are not delivered
  roundTo: number; // fee rounded up to this many DZD
  defaultPrepMin: number;
  driverArrivalMin: number; // before a driver is known
  bufferMin: number;
}

export const DEFAULT_PRICING: PricingConfig = {
  baseFee: 150,
  includedKm: 2,
  perKm: 25,
  maxSingleFee: 300,
  twoStoresFee: 500,
  extraStoreFee: 250,
  threeStoresCap: 700,
  perStoreAfterThree: 75,
  maxFee: 1000,
  maxStores: 10,
  maxDistanceKm: 25,
  roundTo: 5,
  defaultPrepMin: 15,
  driverArrivalMin: 8,
  bufferMin: 2,
};

/** Road meters to km, rounded up to the next half km. */
export function roundKm(meters: number): number {
  return Math.ceil((Math.max(0, meters) / 1000) * 2) / 2;
}

function roundUp(fee: number, step: number): number {
  return step > 0 ? Math.ceil(fee / step) * step : fee;
}

/** One store: base fee for the first km, then per km, up to the cap. */
export function singleStoreFee(km: number, c: PricingConfig = DEFAULT_PRICING): number {
  const fee = c.baseFee + c.perKm * Math.max(0, km - c.includedKm);
  return roundUp(Math.min(c.maxSingleFee, Math.max(c.baseFee, fee)), c.roundTo);
}

/** The whole cart: [km] is the full route store → … → customer. */
export function cartFee(km: number, stores: number, c: PricingConfig = DEFAULT_PRICING): number {
  if (!Number.isInteger(stores) || stores < 1) throw new Error('stores');
  if (stores > c.maxStores) throw new Error('too-many-stores');
  const single = singleStoreFee(km, c);
  if (stores === 1) return single;
  if (stores <= 3) {
    const fee = Math.max(c.twoStoresFee, single + c.extraStoreFee * (stores - 1));
    return roundUp(Math.min(c.threeStoresCap, fee), c.roundTo);
  }
  return roundUp(Math.min(c.maxFee, c.threeStoresCap + c.perStoreAfterThree * (stores - 3)), c.roundTo);
}

/** Minutes until the food reaches the customer. */
export function etaMinutes(p: {
  driverToStoreMin: number;
  prepLeftMin: number;
  storeToClientMin: number;
  bufferMin: number;
}): number {
  return Math.ceil(Math.max(p.driverToStoreMin, p.prepLeftMin) + p.storeToClientMin + p.bufferMin);
}

/** A store's average preparation time, learned from one more order. */
export function learnPrep(avg: number | undefined, samples: number, minutes: number): number {
  if (!avg || samples <= 0) return Math.round(minutes * 10) / 10;
  // Plain average for the first 10 orders, then recent orders count more.
  const weight = samples < 10 ? 1 / (samples + 1) : 0.2;
  return Math.round((avg * (1 - weight) + minutes * weight) * 10) / 10;
}

export async function pricingConfig(): Promise<PricingConfig> {
  const doc = await db.collection('settings').doc('deliveryPricing').get();
  const saved = doc.data() ?? {};
  const out = {...DEFAULT_PRICING};
  for (const key of Object.keys(out) as (keyof PricingConfig)[]) {
    const v = Number(saved[key]);
    if (saved[key] !== undefined && Number.isFinite(v) && v >= 0) out[key] = v;
  }
  return out;
}

// ─── Google Routes ───

type LatLng = {latitude: number; longitude: number};
const toLatLng = (g: GeoPoint | LatLng): LatLng => ({latitude: g.latitude, longitude: g.longitude});

// Routes answers are reused for a while: the store → customer leg never
// changes during an order, and a driver standing still gives the same route.
// Kept in memory and in Firestore (routeCache, server only) so every
// instance shares them. Each reuse saves one paid Routes API call.
const ROUTE_CACHE_MS = 10 * 60_000;
type Route = {meters: number; minutes: number; stopOrder: number[]};
const memoryRoutes = new Map<string, {at: number; route: Route}>();
export const routeStats = {calls: 0, memoryHits: 0, storeHits: 0};

/** Same key for points within ~11 m ([decimals] 4) or ~110 m (3). */
export function routeKey(origin: LatLng, destination: LatLng, stops: LatLng[], decimals: number): string {
  const p = (l: LatLng) => `${l.latitude.toFixed(decimals)},${l.longitude.toFixed(decimals)}`;
  return [p(origin), ...stops.map(p), p(destination)].join('_');
}

/** Road route with reuse: [near] lets points ~110 m apart share an answer
 * (a moving driver), otherwise ~11 m (fees stay exact). */
export async function roadRoute(
  origin: LatLng,
  destination: LatLng,
  stops: LatLng[] = [],
  near = false,
): Promise<Route> {
  const key = routeKey(origin, destination, stops, near ? 3 : 4);
  const now = Date.now();
  const mem = memoryRoutes.get(key);
  if (mem && now - mem.at < ROUTE_CACHE_MS) {
    routeStats.memoryHits++;
    return mem.route;
  }
  const ref = db.collection('routeCache').doc(key);
  try {
    const saved = await ref.get();
    const at = (saved.get('at') as Timestamp | undefined)?.toMillis() ?? 0;
    if (saved.exists && now - at < ROUTE_CACHE_MS) {
      const route = {
        meters: Number(saved.get('meters')),
        minutes: Number(saved.get('minutes')),
        stopOrder: (saved.get('stopOrder') as number[] | undefined) ?? stops.map((_, i) => i),
      };
      memoryRoutes.set(key, {at, route});
      routeStats.storeHits++;
      return route;
    }
  } catch (e) {
    console.warn('routeCache read', e);
  }
  routeStats.calls++;
  const route = await fetchRoadRoute(origin, destination, stops);
  if (memoryRoutes.size > 5000) memoryRoutes.clear();
  memoryRoutes.set(key, {at: now, route});
  ref.set({...route, at: Timestamp.fromMillis(now), expiresAt: Timestamp.fromMillis(now + ROUTE_CACHE_MS)})
    .catch((e) => console.warn('routeCache write', e));
  return route;
}

async function fetchRoadRoute(
  origin: LatLng,
  destination: LatLng,
  stops: LatLng[] = [],
): Promise<{meters: number; minutes: number; stopOrder: number[]}> {
  const body: Record<string, unknown> = {
    origin: {location: {latLng: origin}},
    destination: {location: {latLng: destination}},
    travelMode: 'TWO_WHEELER',
    routingPreference: 'TRAFFIC_AWARE',
  };
  if (stops.length) {
    body.intermediates = stops.map((s) => ({location: {latLng: s}}));
    body.optimizeWaypointOrder = stops.length > 1;
  }
  const res = await fetch('https://routes.googleapis.com/directions/v2:computeRoutes', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Api-Key': ROUTES_API_KEY.value(),
      'X-Goog-FieldMask': 'routes.distanceMeters,routes.duration,routes.optimizedIntermediateWaypointIndex',
    },
    body: JSON.stringify(body),
  });
  const json = (await res.json()) as {
    routes?: {distanceMeters?: number; duration?: string; optimizedIntermediateWaypointIndex?: number[]}[];
    error?: {message?: string};
  };
  const route = json.routes?.[0];
  if (!res.ok || !route) {
    throw new HttpsError('unavailable', `No road route found (${json.error?.message ?? res.status}).`);
  }
  const order = route.optimizedIntermediateWaypointIndex;
  return {
    meters: route.distanceMeters ?? 0,
    minutes: parseInt(route.duration ?? '0', 10) / 60,
    stopOrder: order && order.length === stops.length && order[0] >= 0 ? order : stops.map((_, i) => i),
  };
}

const straightKm = (a: LatLng, b: LatLng) => {
  const r = Math.PI / 180;
  const x = (b.longitude - a.longitude) * r * Math.cos(((a.latitude + b.latitude) / 2) * r);
  const y = (b.latitude - a.latitude) * r;
  return Math.sqrt(x * x + y * y) * 6371;
};

// ─── Quote (customer, before ordering) ───

interface Quote {
  customerId: string;
  storeIds: string[];
  routeStoreIds: string[]; // pickup order; the first store's order carries the fee
  dropoff: GeoPoint;
  distanceKm: number;
  routeMin: number;
  prepMin: number;
  etaMin: number;
  fee: number;
  createdAt: Timestamp;
  expiresAt: Timestamp;
}

async function buildQuote(customerId: string, storeIds: string[], dropoff: LatLng): Promise<Quote> {
  const c = await pricingConfig();
  const ids = [...new Set(storeIds.map(String).filter(Boolean))];
  if (!ids.length) throw new HttpsError('invalid-argument', 'Your cart is empty.');
  if (ids.length > c.maxStores) {
    throw new HttpsError('failed-precondition', `At most ${c.maxStores} stores in one order.`);
  }
  const stores = await Promise.all(ids.map((id) => db.collection('restaurants').doc(id).get()));
  const located = stores.map((s) => {
    const loc = s.get('location') as GeoPoint | undefined;
    if (!s.exists || !loc) throw new HttpsError('failed-precondition', 'A store in your cart has no location.');
    return {id: s.id, loc: toLatLng(loc), prep: Number(s.get('prepAvgMin')) || c.defaultPrepMin};
  });
  // Start at the store farthest from the customer; Google orders the others.
  located.sort((a, b) => straightKm(b.loc, dropoff) - straightKm(a.loc, dropoff));
  const [first, ...rest] = located;
  const route = await roadRoute(first.loc, dropoff, rest.map((s) => s.loc));
  const routeStores = [first, ...route.stopOrder.map((i) => rest[i])];
  const distanceKm = roundKm(route.meters);
  if (distanceKm > c.maxDistanceKm) {
    throw new HttpsError('out-of-range',
      `Too far to deliver (${distanceKm} km by road, max ${c.maxDistanceKm} km).`);
  }
  const prepMin = Math.max(...located.map((s) => s.prep));
  const etaMin = etaMinutes({
    driverToStoreMin: c.driverArrivalMin,
    prepLeftMin: prepMin,
    storeToClientMin: route.minutes,
    bufferMin: c.bufferMin,
  });
  const now = Date.now();
  return {
    customerId,
    storeIds: ids,
    routeStoreIds: routeStores.map((s) => s.id),
    dropoff: new GeoPoint(dropoff.latitude, dropoff.longitude),
    distanceKm,
    routeMin: Math.round(route.minutes * 10) / 10,
    prepMin: Math.round(prepMin),
    etaMin,
    fee: cartFee(distanceKm, ids.length, c),
    createdAt: Timestamp.fromMillis(now),
    expiresAt: Timestamp.fromMillis(now + 30 * 60_000),
  };
}

function readLatLng(data: unknown): LatLng {
  const d = (data ?? {}) as {lat?: unknown; lng?: unknown};
  const latitude = Number(d.lat), longitude = Number(d.lng);
  if (d.lat == null || d.lng == null || !Number.isFinite(latitude) || !Number.isFinite(longitude) ||
      Math.abs(latitude) > 90 || Math.abs(longitude) > 180) {
    throw new HttpsError('invalid-argument', 'Choose your delivery address on the map.');
  }
  return {latitude, longitude};
}

/** Customer cart → fee, km and minutes; the order keeps this quote. */
export const quoteDelivery = onCall({region: REGION, secrets: [ROUTES_API_KEY]}, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) throw new HttpsError('unauthenticated', 'Sign in first.');
  const storeIds = Array.isArray(request.data?.storeIds) ? request.data.storeIds : [];
  const quote = await buildQuote(uid, storeIds, readLatLng(request.data));
  const ref = db.collection('deliveryQuotes').doc(randomUUID());
  await ref.set(quote);
  return {
    quoteId: ref.id,
    fee: quote.fee,
    distanceKm: quote.distanceKm,
    routeMin: quote.routeMin,
    prepMin: quote.prepMin,
    etaMin: quote.etaMin,
    stores: quote.storeIds.length,
    routeStoreIds: quote.routeStoreIds,
  };
});

// ─── Orders: the server sets the fee and the time ───

/** Applies the quote to a new order (or prices it fresh): the app's own
 * delivery fee is never trusted. */
export const priceNewOrder = onDocumentCreated(
  {document: 'orders/{orderId}', region: REGION, secrets: [ROUTES_API_KEY]},
  async (event) => {
    const snap = event.data;
    if (!snap) return;
    const order = snap.data();
    const quoteId = typeof order.deliveryQuoteId === 'string' ? order.deliveryQuoteId : '';
    // Orders from app versions without automatic delivery keep their old
    // price until everyone has the update.
    if (!quoteId) return;
    let quote: Quote | null = null;
    if (quoteId) {
      const q = await db.collection('deliveryQuotes').doc(quoteId).get();
      const data = q.data() as Quote | undefined;
      if (data && data.customerId === order.customerId &&
          data.storeIds.includes(order.restaurantId) &&
          data.expiresAt.toMillis() > Date.now()) {
        quote = data;
      }
    }
    let fresh = false;
    if (!quote) {
      const loc = order.deliveryLocation as GeoPoint | undefined;
      try {
        quote = loc ? await buildQuote(order.customerId, [order.restaurantId], toLatLng(loc)) : null;
        fresh = !!quote;
      } catch (e) {
        console.warn('priceNewOrder: no route for', snap.id, e);
      }
    }
    const c = await pricingConfig();
    const grouped = !!quote && !fresh && quote.storeIds.length > 1;
    const lead = !grouped || quote!.routeStoreIds[0] === order.restaurantId;
    const fee = quote ? (lead ? quote.fee : 0) : c.baseFee;
    const oldFee = Number(order.deliveryFee) || 0;
    const total = Math.round(((Number(order.total) || 0) - oldFee + fee) * 100) / 100;
    const etaMin = quote?.etaMin ?? c.defaultPrepMin + c.driverArrivalMin + 10;
    const created = (order.createdAt as Timestamp | undefined)?.toMillis() ?? Date.now();
    await snap.ref.update({
      deliveryFee: fee,
      total,
      driverEarning: fee,
      deliveryPricing: {
        auto: true,
        quoteId: quote && !fresh ? quoteId : null,
        distanceKm: quote?.distanceKm ?? null,
        routeMin: quote?.routeMin ?? null,
        prepMin: quote?.prepMin ?? c.defaultPrepMin,
        stores: grouped ? quote!.storeIds.length : 1,
      },
      ...(grouped ? {
        deliveryGroupId: quoteId,
        deliveryLead: lead,
        deliveryGroupStores: quote!.routeStoreIds,
      } : {}),
      eta: {minutes: etaMin, stage: 'waiting', updatedAt: FieldValue.serverTimestamp()},
      estimatedDeliveryTime: Timestamp.fromMillis(created + etaMin * 60_000),
      'statusAt.pending': FieldValue.serverTimestamp(),
    });
  },
);

/** Status times, preparation-time learning, one driver for a multi-store
 * cart, and a fresh time when the driver or the stage changes. */
export const trackOrderDelivery = onDocumentUpdated(
  {document: 'orders/{orderId}', region: REGION, secrets: [ROUTES_API_KEY]},
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    const ref = event.data?.after.ref;
    if (!before || !after || !ref) return;
    const updates: Record<string, unknown> = {};

    if (before.status !== after.status) {
      updates[`statusAt.${after.status}`] = FieldValue.serverTimestamp();
      // Learn how long this store takes: accepted → ready (or picked up).
      const confirmed = (after.statusAt?.confirmed as Timestamp | undefined)?.toMillis();
      if (['ready', 'pickedUp'].includes(after.status) && confirmed && !after.prepLearned) {
        const minutes = (Date.now() - confirmed) / 60_000;
        updates.prepLearned = true;
        if (minutes >= 2 && minutes <= 120) {
          await db.runTransaction(async (tx) => {
            const store = db.collection('restaurants').doc(after.restaurantId);
            const s = await tx.get(store);
            const samples = Number(s.get('prepSamples')) || 0;
            tx.update(store, {
              prepAvgMin: learnPrep(Number(s.get('prepAvgMin')) || undefined, samples, minutes),
              prepSamples: samples + 1,
            });
          });
        }
      }
    }

    // A store of a multi-store cart cancelled: the customer pays for the
    // stores still in the trip, and the fee moves on if the first one left.
    if (after.deliveryGroupId && before.status !== 'cancelled' && after.status === 'cancelled') {
      try {
        await repriceGroup(after.deliveryGroupId as string);
      } catch (e) {
        console.warn('trackOrderDelivery: reprice', ref.id, e);
      }
    }

    // A multi-store cart has one driver: the one who took the first store's
    // order picks up at the other stores too.
    if (after.deliveryGroupId && after.deliveryLead && after.driverId && !before.driverId) {
      const siblings = await db.collection('orders')
        .where('deliveryGroupId', '==', after.deliveryGroupId).get();
      const batch = db.batch();
      let n = 0;
      for (const s of siblings.docs) {
        if (s.id === ref.id || s.get('driverId') || s.get('status') === 'cancelled') continue;
        batch.update(s.ref, {driverId: after.driverId, pendingDriverId: null});
        n++;
      }
      if (n) await batch.commit();
    }

    const auto = after.deliveryPricing?.auto === true;
    const driverChanged = auto && after.driverId && after.driverId !== before.driverId;
    const stageChanged = auto && before.status !== after.status && ['pickedUp', 'ready'].includes(after.status);
    if (driverChanged || stageChanged) {
      try {
        Object.assign(updates, await freshEta({...after, statusAt: {...after.statusAt}}));
      } catch (e) {
        console.warn('trackOrderDelivery: eta', ref.id, e);
      }
    }
    if (Object.keys(updates).length) await ref.update(updates);
  },
);

const ACTIVE = ['confirmed', 'preparing', 'ready', 'pickedUp'];

/** Prices a multi-store trip again for the stores that did not cancel. */
export async function repriceGroup(groupId: string): Promise<void> {
  const group = await db.collection('orders').where('deliveryGroupId', '==', groupId).get();
  const live = group.docs.filter((d) => d.get('status') !== 'cancelled');
  if (!live.length) return;
  // Once food is on the way the trip is fixed.
  if (live.some((d) => ['pickedUp', 'delivered'].includes(String(d.get('status'))))) return;
  const route = (group.docs[0].get('deliveryGroupStores') as string[] | undefined) ?? [];
  const byStore = new Map(live.map((d) => [d.get('restaurantId') as string, d]));
  const remaining = route.filter((id) => byStore.has(id));
  for (const d of live) if (!remaining.includes(d.get('restaurantId'))) remaining.push(d.get('restaurantId'));
  const drop = live[0].get('deliveryLocation') as GeoPoint;
  const quote = await buildQuote(live[0].get('customerId'), remaining, toLatLng(drop));
  const leadStore = quote.routeStoreIds[0];
  const batch = db.batch();
  for (const d of live) {
    const isLead = d.get('restaurantId') === leadStore;
    const fee = isLead ? quote.fee : 0;
    const oldFee = Number(d.get('deliveryFee')) || 0;
    batch.update(d.ref, {
      deliveryFee: fee,
      total: Math.round(((Number(d.get('total')) || 0) - oldFee + fee) * 100) / 100,
      driverEarning: fee,
      deliveryLead: isLead,
      deliveryGroupStores: quote.routeStoreIds,
      'deliveryPricing.distanceKm': quote.distanceKm,
      'deliveryPricing.stores': remaining.length,
    });
  }
  await batch.commit();
}

/** The time left from where the driver is now. */
export async function freshEta(order: FirebaseFirestore.DocumentData): Promise<Record<string, unknown>> {
  const c = await pricingConfig();
  const drop = order.deliveryLocation as GeoPoint | undefined;
  if (!order.driverId || !drop || !ACTIVE.includes(order.status)) return {};
  const pos = await db.collection('driver_locations').doc(order.driverId).get();
  const lat = Number(pos.get('latitude')), lng = Number(pos.get('longitude'));
  const seen = (pos.get('timestamp') as Timestamp | undefined)?.toMillis() ?? 0;
  if (!pos.exists || !Number.isFinite(lat) || !Number.isFinite(lng) || Date.now() - seen > 15 * 60_000) {
    return {};
  }
  const driver = {latitude: lat, longitude: lng};
  let minutes: number;
  let stage: string;
  if (order.status === 'pickedUp') {
    minutes = Math.ceil((await roadRoute(driver, toLatLng(drop), [], true)).minutes + c.bufferMin);
    stage = 'toCustomer';
  } else {
    const store = await db.collection('restaurants').doc(order.restaurantId).get();
    const storeLoc = store.get('location') as GeoPoint | undefined;
    if (!storeLoc) return {};
    const [toStore, toClient] = await Promise.all([
      roadRoute(driver, toLatLng(storeLoc), [], true),
      // Same for the whole order: answered from the cache after the first.
      roadRoute(toLatLng(storeLoc), toLatLng(drop)),
    ]);
    const prep = Number(order.deliveryPricing?.prepMin) || c.defaultPrepMin;
    const confirmed = (order.statusAt?.confirmed as Timestamp | undefined)?.toMillis();
    const prepLeft = order.status === 'ready' ? 0 :
      Math.max(0, prep - (confirmed ? (Date.now() - confirmed) / 60_000 : 0));
    minutes = etaMinutes({
      driverToStoreMin: toStore.minutes,
      prepLeftMin: prepLeft,
      storeToClientMin: toClient.minutes,
      bufferMin: c.bufferMin,
    });
    stage = 'toStore';
  }
  return {
    eta: {minutes, stage, updatedAt: FieldValue.serverTimestamp()},
    estimatedDeliveryTime: Timestamp.fromMillis(Date.now() + minutes * 60_000),
  };
}

/** How often (minutes) an order on the way gets a new time from Google.
 * In between, the apps count down from the last one (etaMinutesNow). */
export const ETA_REROUTE_MIN = 3;

/** Whether the minute job should ask Google again for this order. */
export function needsReroute(order: FirebaseFirestore.DocumentData, nowMs: number): boolean {
  const stage = order.status === 'pickedUp' ? 'toCustomer' : 'toStore';
  const at = (order.eta?.updatedAt as Timestamp | undefined)?.toMillis?.();
  if (!at || order.eta?.stage !== stage) return true;
  return nowMs - at >= ETA_REROUTE_MIN * 60_000;
}

/** Runs [fn] on [items], at most [n] at a time (Routes API stays smooth). */
async function inBatches<T>(items: T[], n: number, fn: (t: T) => Promise<void>): Promise<void> {
  for (let i = 0; i < items.length; i += n) await Promise.all(items.slice(i, i + n).map(fn));
}

/** Every minute: the same up-to-date time for customer, store and driver.
 * Every active order is covered (pages of 300), but Google is asked again
 * only every few minutes per order or when the stage changes. */
export const refreshDeliveryEtas = onSchedule(
  {schedule: 'every 1 minutes', region: REGION, secrets: [ROUTES_API_KEY], timeoutSeconds: 120},
  async () => {
    const started = Date.now();
    let last: FirebaseFirestore.QueryDocumentSnapshot | undefined;
    let seen = 0, rerouted = 0;
    const calls0 = routeStats.calls;
    for (;;) {
      let q = db.collection('orders').where('status', 'in', ACTIVE)
        .orderBy(FieldPath.documentId()).limit(300);
      if (last) q = q.startAfter(last);
      const page = await q.get();
      seen += page.size;
      const due = page.docs.filter((d) =>
        d.get('driverId') && d.get('deliveryPricing.auto') === true && needsReroute(d.data(), Date.now()));
      await inBatches(due, 25, async (d) => {
        try {
          const updates = await freshEta(d.data());
          if (Object.keys(updates).length) {
            await d.ref.update(updates);
            rerouted++;
          }
        } catch (e) {
          console.warn('refreshDeliveryEtas', d.id, e);
        }
      });
      if (page.size < 300) break;
      last = page.docs[page.size - 1];
      if (Date.now() - started > 90_000) {
        console.warn('refreshDeliveryEtas: out of time, the rest next minute', {seen});
        break;
      }
    }
    console.log('refreshDeliveryEtas', {seen, rerouted, routesCalls: routeStats.calls - calls0});
  },
);
