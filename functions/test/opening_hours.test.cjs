const test = require('node:test');
const assert = require('node:assert/strict');
const {isOpenAt, shouldBeOpen} = require('../lib/opening_hours.js');

// Algeria is UTC+1: 08:00 UTC is 09:00 in Algiers. 3 Nov 2026 is a Tuesday.
const algiers = (day, hour, minute) =>
  new Date(Date.UTC(2026, 10, day, hour - 1, minute));

const hours = {
  tue: {open: '09:00', close: '23:00'},
  wed: {open: '18:00', close: '02:00'},
  thu: {closed: true},
};

test('opens and closes on time in Algeria time', () => {
  assert.equal(isOpenAt(hours, algiers(3, 8, 59)), false);
  assert.equal(isOpenAt(hours, algiers(3, 9, 0)), true);
  assert.equal(isOpenAt(hours, algiers(3, 22, 59)), true);
  assert.equal(isOpenAt(hours, algiers(3, 23, 0)), false);
});

test('hours past midnight carry into a closed next day', () => {
  assert.equal(isOpenAt(hours, algiers(4, 23, 30)), true);
  assert.equal(isOpenAt(hours, algiers(5, 1, 59)), true);
  assert.equal(isOpenAt(hours, algiers(5, 2, 0)), false);
});

test('emergency closure beats the schedule; no schedule keeps the switch', () => {
  const open = algiers(3, 12, 0);
  assert.equal(shouldBeOpen({scheduleEnabled: true, openingHours: hours}, open), true);
  assert.equal(
    shouldBeOpen({scheduleEnabled: true, openingHours: hours, emergencyClosed: true}, open),
    false,
  );
  assert.equal(shouldBeOpen({isOpen: false}, open), false);
  assert.equal(shouldBeOpen({isOpen: true}, open), true);
});

test('a store suspended for missed orders stays closed whatever its hours say', () => {
  const open = algiers(3, 12, 0);
  const until = (millis) => ({toMillis: () => millis});
  const store = {scheduleEnabled: true, openingHours: hours};
  assert.equal(shouldBeOpen({...store, temporaryClosureUntil: until(open.getTime() + 60_000)}, open), false);
  assert.equal(shouldBeOpen({...store, temporaryClosureUntil: until(open.getTime() - 60_000)}, open), true);
  assert.equal(shouldBeOpen({isOpen: true, temporaryClosureUntil: until(open.getTime() + 60_000)}, open), false);
});

test('drivers: manual stays online until switched off', () => {
  const {driverWantsToWork} = require('../lib/opening_hours.js');
  const now = algiers(3, 3, 0);
  assert.equal(driverWantsToWork({}, now), true);
  assert.equal(driverWantsToWork({availabilityMode: 'manual'}, now), true);
  assert.equal(driverWantsToWork({manualOffline: true}, now), false);
});

test('drivers: scheduled follows work hours unless overridden by hand', () => {
  const {driverWantsToWork} = require('../lib/opening_hours.js');
  const until = (ms) => ({toMillis: () => ms});
  const driver = {availabilityMode: 'scheduled', workHours: hours, manualOffline: true};
  const working = algiers(3, 12, 0);
  const off = algiers(3, 23, 30);
  assert.equal(driverWantsToWork(driver, working), true);
  assert.equal(driverWantsToWork(driver, off), false);
  assert.equal(
    driverWantsToWork({...driver, overrideOnline: true, overrideUntil: until(off.getTime() + 60_000)}, off),
    true,
  );
  assert.equal(
    driverWantsToWork({...driver, overrideOnline: false, overrideUntil: until(working.getTime() + 60_000)}, working),
    false,
  );
  // An override that ran out gives way to the work hours again.
  assert.equal(
    driverWantsToWork({...driver, overrideOnline: false, overrideUntil: until(working.getTime() - 1)}, working),
    true,
  );
});
