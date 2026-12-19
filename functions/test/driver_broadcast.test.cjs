const test = require('node:test');
const assert = require('node:assert/strict');
const {distanceKm, driverPosition, pickNearbyDrivers} = require('../lib/driver_broadcast_policy.js');

// Djelfa: the store and a few drivers around it.
const store = {lat: 34.6704, lng: 3.2632};
const now = Date.parse('2026-11-17T21:00:00Z');

test('distanceKm measures roughly right', () => {
  assert.equal(Math.round(distanceKm(store, store) * 1000), 0);
  // 0.01 degree of latitude is about 1.1 km.
  assert.ok(Math.abs(distanceKm(store, {lat: store.lat + 0.01, lng: store.lng}) - 1.11) < 0.02);
});

test('a recent live position wins, an old one falls back to the saved one', () => {
  const saved = {lat: 34.7, lng: 3.3};
  const fresh = {lat: 34.68, lng: 3.26, atMillis: now - 5 * 60_000};
  const stale = {lat: 34.68, lng: 3.26, atMillis: now - 2 * 3600_000};
  assert.deepEqual(driverPosition({id: 'a', live: fresh, saved}, now), {lat: 34.68, lng: 3.26});
  assert.deepEqual(driverPosition({id: 'a', live: stale, saved}, now), saved);
  assert.equal(driverPosition({id: 'a', saved: {lat: 0, lng: 0}}, now), null);
});

test('drivers within 5 km are picked, nearest first, others left out', () => {
  const result = pickNearbyDrivers(store, [
    {id: 'far', saved: {lat: 35.2, lng: 3.26}}, // ~58 km
    {id: 'near', saved: {lat: 34.672, lng: 3.264}},
    {id: 'mid', saved: {lat: 34.69, lng: 3.27}},
    {id: 'nowhere'},
  ], now);
  assert.equal(result.radiusKm, 5);
  assert.deepEqual(result.drivers.map((d) => d.id), ['near', 'mid']);
});

test('nobody within 5 km widens to 10 km, then nobody at all', () => {
  const at8km = {id: 'eight', saved: {lat: store.lat + 0.072, lng: store.lng}};
  assert.deepEqual(pickNearbyDrivers(store, [at8km], now), {
    radiusKm: 10, drivers: [{id: 'eight', km: distanceKm(store, at8km.saved)}],
  });
  assert.deepEqual(pickNearbyDrivers(store, [{id: 'x', saved: {lat: 36, lng: 3}}], now), {
    radiusKm: 10, drivers: [],
  });
});
