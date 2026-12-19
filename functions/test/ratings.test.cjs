const test = require('node:test');
const assert = require('node:assert/strict');
const {scoreOf, recentAverage, ALLOWED, TAGS, ratingId} = require('../lib/ratings.js');

test('who may rate whom', () => {
  assert.deepEqual(ALLOWED.customer, ['store', 'driver']);
  assert.deepEqual(ALLOWED.store, ['driver', 'customer']);
  assert.deepEqual(ALLOWED.driver, ['store', 'customer']);
  assert.ok(TAGS.customer.includes('not_there'));
  assert.equal(ratingId('o1', 'customer', 'store'), 'o1_customer_store');
});

test('score: one early rating does not decide everything', () => {
  assert.equal(scoreOf([]), 0);
  assert.equal(scoreOf([1]), 3.3); // (4*3 + 1) / 4
  assert.equal(scoreOf([5]), 4.3);
  assert.equal(scoreOf(Array(20).fill(5)), 4.9);
  assert.equal(scoreOf(Array(20).fill(2)), 2.3);
});

test('recent average needs 20 ratings', () => {
  assert.equal(recentAverage(Array(19).fill(2)), null);
  assert.equal(recentAverage([...Array(20).fill(2), ...Array(30).fill(5)]), 2);
});
