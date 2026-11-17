const test = require('node:test');
const assert = require('node:assert/strict');
const {
  isQualifyingRestaurantDay,
  requiredQualifyingRestaurants,
  shouldNotifyAdmin,
} = require('../lib/affiliate_metrics.js');

test('requires a ceiling of 70 percent of approved restaurants', () => {
  assert.equal(requiredQualifyingRestaurants(10), 7);
  assert.equal(requiredQualifyingRestaurants(11), 8);
  assert.equal(requiredQualifyingRestaurants(0), 0);
});

test('a restaurant day qualifies only when 70 percent each have ten orders', () => {
  assert.equal(
    isQualifyingRestaurantDay(10, new Map([['r1', 10], ['r2', 12], ['r3', 9], ['r4', 10], ['r5', 10], ['r6', 10], ['r7', 10], ['r8', 10]])),
    true,
  );
  assert.equal(
    isQualifyingRestaurantDay(10, new Map([['r1', 10], ['r2', 12], ['r3', 9], ['r4', 10], ['r5', 10], ['r6', 10]])),
    false,
  );
  assert.equal(isQualifyingRestaurantDay(0, new Map()), false);
});

test('notifies once a month has seven distinct qualifying days', () => {
  const sixDays = [
    '2026-11-01',
    '2026-11-02',
    '2026-11-03',
    '2026-11-04',
    '2026-11-05',
    '2026-11-06',
  ];
  assert.equal(shouldNotifyAdmin(sixDays, '2026-11-06', true), false);
  assert.equal(shouldNotifyAdmin(sixDays, '2026-11-07', false), false);
  assert.equal(shouldNotifyAdmin(sixDays, '2026-11-07', true), true);
});
