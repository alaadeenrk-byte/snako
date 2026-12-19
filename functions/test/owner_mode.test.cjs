const test = require('node:test');
const assert = require('node:assert/strict');
const {hashPin, isValidPin, lockDurationMs, pinMatches} = require('../lib/owner_mode.js');

test('owner PIN is 4 to 6 digits only', () => {
  for (const ok of ['1234', '123456', '0000']) assert.equal(isValidPin(ok), true);
  for (const bad of ['123', '1234567', '12a4', '', 1234, null, ' 1234']) assert.equal(isValidPin(bad), false);
});

test('the PIN is stored as a salted hash and only the right PIN matches', () => {
  const salt = 'a1b2c3';
  const hash = hashPin('2468', salt);
  assert.notEqual(hash, '2468');
  assert.equal(pinMatches('2468', salt, hash), true);
  assert.equal(pinMatches('2469', salt, hash), false);
  // Same PIN, another salt: another hash.
  assert.notEqual(hashPin('2468', 'zzz'), hash);
});

test('each PIN lock lasts twice as long as the last one, at most a day', () => {
  assert.equal(lockDurationMs(0), 10 * 60_000);
  assert.equal(lockDurationMs(1), 20 * 60_000);
  assert.equal(lockDurationMs(3), 80 * 60_000);
  assert.equal(lockDurationMs(20), 24 * 3600_000);
});
