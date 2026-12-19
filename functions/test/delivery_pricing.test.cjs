const test = require('node:test');
const assert = require('node:assert/strict');
const {roundKm, singleStoreFee, cartFee, etaMinutes, learnPrep} = require('../lib/delivery_pricing.js');

test('road meters round up to the next half km', () => {
  assert.equal(roundKm(1920), 2);
  assert.equal(roundKm(2001), 2.5);
  assert.equal(roundKm(6080), 6.5);
  assert.equal(roundKm(0), 0);
});

test('one store: 150 DZD up to 2 km, 25 DZD per km, 300 DZD cap', () => {
  assert.equal(singleStoreFee(1), 150);
  assert.equal(singleStoreFee(2), 150);
  assert.equal(singleStoreFee(3), 175);
  assert.equal(singleStoreFee(4), 200);
  assert.equal(singleStoreFee(6.5), 265); // real Djelfa route of 6.08 km
  assert.equal(singleStoreFee(8), 300);
  assert.equal(singleStoreFee(12.9), 300);
});

test('multi-store cart: one driver, one fee', () => {
  assert.equal(cartFee(2, 2), 500);
  assert.equal(cartFee(8, 2), 550);
  assert.equal(cartFee(2, 3), 650);
  assert.equal(cartFee(4, 3), 700);
  assert.equal(cartFee(4, 4), 775);
  assert.equal(cartFee(4, 7), 1000);
  assert.equal(cartFee(4, 10), 1000);
  assert.throws(() => cartFee(4, 11), /too-many-stores/);
});

test('time: wait for the slower of driver and kitchen, then the ride', () => {
  assert.equal(etaMinutes({driverToStoreMin: 6, prepLeftMin: 15, storeToClientMin: 10.7, bufferMin: 2}), 28);
  assert.equal(etaMinutes({driverToStoreMin: 20, prepLeftMin: 5, storeToClientMin: 6.5, bufferMin: 2}), 29);
});

test('preparation time is learned from real orders', () => {
  assert.equal(learnPrep(undefined, 0, 12), 12);
  assert.equal(learnPrep(12, 1, 18), 15); // average of 12 and 18
  assert.equal(learnPrep(15, 20, 25), 17); // later orders count 20%
});

const {needsReroute, routeKey, ETA_REROUTE_MIN} = require('../lib/delivery_pricing.js');
const {Timestamp} = require('firebase-admin/firestore');

test('ETA job asks Google again only every few minutes or on a new stage', () => {
  const now = Date.parse('2026-11-19T12:00:00Z');
  const at = (minAgo) => ({updatedAt: Timestamp.fromMillis(now - minAgo * 60_000)});
  // No time yet, or the old "waiting" stage: ask.
  assert.equal(needsReroute({status: 'confirmed'}, now), true);
  assert.equal(needsReroute({status: 'confirmed', eta: {...at(0), stage: 'waiting'}}, now), true);
  // Fresh time for the right stage: count down in the apps.
  assert.equal(needsReroute({status: 'preparing', eta: {...at(1), stage: 'toStore'}}, now), false);
  assert.equal(needsReroute({status: 'pickedUp', eta: {...at(2), stage: 'toCustomer'}}, now), false);
  // Old enough, or the food was picked up: ask again.
  assert.equal(needsReroute({status: 'ready', eta: {...at(ETA_REROUTE_MIN), stage: 'toStore'}}, now), true);
  assert.equal(needsReroute({status: 'pickedUp', eta: {...at(1), stage: 'toStore'}}, now), true);
});

test('route reuse keys: exact for fees, near for a moving driver', () => {
  const a = {latitude: 34.67041, longitude: 3.25031};
  const b = {latitude: 34.68012, longitude: 3.26044};
  const a2 = {latitude: 34.67043, longitude: 3.25033}; // ~3 m away
  const a3 = {latitude: 34.6702, longitude: 3.2501}; // ~25 m away, other 11 m cell
  assert.equal(routeKey(a, b, [], 4), routeKey(a2, b, [], 4));
  assert.notEqual(routeKey(a, b, [], 4), routeKey(a3, b, [], 4));
  assert.equal(routeKey(a, b, [], 3), routeKey(a3, b, [], 3));
  assert.ok(!routeKey(a, b, [a2], 4).includes('/'));
});
