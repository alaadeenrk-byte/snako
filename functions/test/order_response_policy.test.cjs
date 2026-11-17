const test = require('node:test');
const assert = require('node:assert/strict');
const {
  algeriaDayKey,
  nextMissedOrderCount,
  nextStoreResponseTask,
} = require('../lib/order_response_policy.js');

test('schedules store reminders every 30 seconds and times out at five minutes', () => {
  const start = 1_800_000_000_000;
  assert.deepEqual(nextStoreResponseTask(start, 0), {
    reminderNumber: 1,
    scheduleAtMillis: start + 30_000,
    action: 'remind',
  });
  assert.deepEqual(nextStoreResponseTask(start, 8), {
    reminderNumber: 9,
    scheduleAtMillis: start + 270_000,
    action: 'remind',
  });
  assert.deepEqual(nextStoreResponseTask(start, 9), {
    reminderNumber: 10,
    scheduleAtMillis: start + 300_000,
    action: 'timeout',
  });
});

test('counts missed orders by Algeria local day and resets after midnight', () => {
  const beforeMidnightUtc = new Date('2026-11-05T22:59:00.000Z');
  const afterMidnightUtc = new Date('2026-11-05T23:01:00.000Z');
  const yesterday = algeriaDayKey(beforeMidnightUtc);
  const today = algeriaDayKey(afterMidnightUtc);
  assert.equal(yesterday, '2026-11-05');
  assert.equal(today, '2026-11-06');
  assert.equal(nextMissedOrderCount(yesterday, 2, today), 1);
  assert.equal(nextMissedOrderCount(today, 2, today), 3);
});
