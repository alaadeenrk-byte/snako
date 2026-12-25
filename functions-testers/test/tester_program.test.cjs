const test = require('node:test');
const assert = require('node:assert/strict');
const {generateKeyPairSync, verify} = require('node:crypto');
const {
  normalizeEmail, parseSignup, signupId, planFor, ascToken, addTestFlightTester,
  overLimit, TESTFLIGHT_APP, mergeProgram, DEFAULT_PROGRAM,
} = require('../lib/tester_program.js');

test('emails are trimmed, lower-cased and checked', () => {
  assert.equal(normalizeEmail('  Deen@EngineX.ink '), 'deen@enginex.ink');
  assert.equal(normalizeEmail('a@b.co'), 'a@b.co');
  for (const bad of ['', 'x', 'a@b', 'a@b.c', 'a b@c.com', 'a@b.123', '<a>@b.com', 42, null]) {
    assert.equal(normalizeEmail(bad), null, String(bad));
  }
});

test('sign-up input', () => {
  assert.deepEqual(parseSignup({email: 'A@b.com', app: 'driver', platform: 'ios', lang: 'en'}),
    {email: 'a@b.com', app: 'driver', platform: 'ios', lang: 'en'});
  assert.equal(parseSignup({email: 'a@b.com', app: 'driver', platform: 'ios'}).lang, 'ar');
  assert.deepEqual(parseSignup({email: 'nope', app: 'driver', platform: 'ios'}), {error: 'bad_email'});
  assert.deepEqual(parseSignup({email: 'a@b.com', app: 'admin', platform: 'ios'}), {error: 'bad_app'});
  assert.deepEqual(parseSignup({email: 'a@b.com', app: 'driver', platform: 'windows'}), {error: 'bad_platform'});
  assert.deepEqual(parseSignup(null), {error: 'bad_email'});
});

test('one document per email, app and platform', () => {
  const a = signupId({email: 'a@b.com', app: 'customer', platform: 'ios'});
  assert.match(a, /^customer_ios_[0-9a-f]{32}$/);
  assert.equal(a, signupId({email: 'a@b.com', app: 'customer', platform: 'ios'}));
  assert.notEqual(a, signupId({email: 'a@b.com', app: 'customer', platform: 'android'}));
  assert.ok(!a.includes('a@b.com'));
});

test('nothing switched on: not ready', () => {
  assert.deepEqual(planFor({}, 'customer', 'ios'),
    {enabled: false, betaGroupId: null, redirect: TESTFLIGHT_APP, next: 'not_ready'});
  const p = planFor({}, 'driver', 'android');
  assert.equal(p.enabled, false);
  assert.equal(p.redirect, 'https://play.google.com/apps/testing/com.snako.driver');
  // switched on but nothing to send them to
  assert.equal(planFor({partner: {ios: {enabled: true}}}, 'partner', 'ios').enabled, false);
});

test('iOS plans', () => {
  assert.deepEqual(planFor({customer: {ios: {enabled: true, betaGroupId: 'g1'}}}, 'customer', 'ios'),
    {enabled: true, betaGroupId: 'g1', redirect: TESTFLIGHT_APP, next: 'testflight_email'});
  assert.deepEqual(
    planFor({customer: {ios: {enabled: true, betaGroupId: 'g1', publicLink: 'https://testflight.apple.com/join/AbC'}}}, 'customer', 'ios'),
    {enabled: true, betaGroupId: 'g1', redirect: 'https://testflight.apple.com/join/AbC', next: 'testflight_link'});
  // a non-https link is ignored
  assert.equal(planFor({customer: {ios: {enabled: true, betaGroupId: 'g', publicLink: 'javascript:alert(1)'}}}, 'customer', 'ios').redirect, TESTFLIGHT_APP);
});

test('Android plans', () => {
  assert.deepEqual(planFor({driver: {android: {enabled: true, groupUrl: 'https://groups.google.com/g/snako-testers'}}}, 'driver', 'android'),
    {enabled: true, betaGroupId: null, redirect: 'https://groups.google.com/g/snako-testers', next: 'join_group'});
  assert.deepEqual(planFor({driver: {android: {enabled: true}}}, 'driver', 'android'),
    {enabled: true, betaGroupId: null, redirect: 'https://play.google.com/apps/testing/com.snako.driver', next: 'opt_in'});
});

test('App Store Connect token is a valid ES256 JWT', () => {
  const {privateKey, publicKey} = generateKeyPairSync('ec', {namedCurve: 'P-256'});
  const p8 = privateKey.export({type: 'pkcs8', format: 'pem'});
  const token = ascToken({keyId: 'KID123', issuerId: 'iss-1', p8}, 1000);
  const [h, p, s] = token.split('.');
  assert.deepEqual(JSON.parse(Buffer.from(h, 'base64url')), {alg: 'ES256', kid: 'KID123', typ: 'JWT'});
  assert.deepEqual(JSON.parse(Buffer.from(p, 'base64url')), {iss: 'iss-1', iat: 1000, exp: 1900, aud: 'appstoreconnect-v1'});
  assert.equal(Buffer.from(s, 'base64url').length, 64);
  assert.ok(verify('sha256', Buffer.from(`${h}.${p}`), {key: publicKey, dsaEncoding: 'ieee-p1363'}, Buffer.from(s, 'base64url')));
  // a key pasted with literal \n still works
  assert.ok(ascToken({keyId: 'k', issuerId: 'i', p8: p8.replace(/\n/g, '\\n')}));
});

function fakeFetch(answers) {
  const calls = [];
  const f = async (url, init) => {
    calls.push({url, method: init.method, body: init.body && JSON.parse(init.body)});
    const a = answers.shift();
    return {status: a.status, json: async () => a.body || {}};
  };
  f.calls = calls;
  return f;
}

test('new tester is created in the group', async () => {
  const f = fakeFetch([{status: 201}]);
  assert.equal(await addTestFlightTester(f, 't', 'g1', 'a@b.com'), 'added');
  assert.equal(f.calls[0].url, 'https://api.appstoreconnect.apple.com/v1/betaTesters');
  assert.deepEqual(f.calls[0].body.data.relationships.betaGroups.data, [{type: 'betaGroups', id: 'g1'}]);
  assert.equal(f.calls[0].body.data.attributes.email, 'a@b.com');
});

test('existing tester is added to the group', async () => {
  const f = fakeFetch([{status: 409}, {status: 200, body: {data: [{id: 'T9'}]}}, {status: 204}]);
  assert.equal(await addTestFlightTester(f, 't', 'g1', 'a+x@b.com'), 'already');
  assert.match(f.calls[1].url, /filter\[email\]=a%2Bx%40b\.com/);
  assert.equal(f.calls[2].url, 'https://api.appstoreconnect.apple.com/v1/betaGroups/g1/relationships/betaTesters');
  assert.deepEqual(f.calls[2].body, {data: [{type: 'betaTesters', id: 'T9'}]});
});

test('API errors are reported', async () => {
  const f = fakeFetch([{status: 403, body: {errors: [{detail: 'not allowed'}]}}]);
  await assert.rejects(addTestFlightTester(f, 't', 'g', 'a@b.com'), /403: not allowed/);
});

test('five sign-ups a day per email', () => {
  const now = 10 * 86400000;
  assert.equal(overLimit(undefined, now), false);
  assert.equal(overLimit([now - 1, now - 2, now - 3, now - 4], now), false);
  assert.equal(overLimit([now - 1, now - 2, now - 3, now - 4, now - 5], now), true);
  assert.equal(overLimit(Array(9).fill(now - 2 * 86400000), now), false);
});

test('built-in settings turn on iPhone and Android for every app', () => {
  const cfg = mergeProgram(DEFAULT_PROGRAM, undefined);
  for (const app of ['customer', 'driver', 'partner']) {
    const ios = planFor(cfg, app, 'ios');
    assert.equal(ios.enabled, true);
    assert.equal(ios.next, 'testflight_link');
    assert.match(ios.redirect, /^https:\/\/testflight\.apple\.com\/join\/[A-Za-z0-9]{8}$/);
    assert.match(ios.betaGroupId, /^[0-9a-f-]{36}$/);
    const android = planFor(cfg, app, 'android');
    assert.deepEqual([android.enabled, android.next, android.redirect],
      [true, 'join_group', 'https://groups.google.com/g/snako-testers']);
  }
});

test('Firestore settings override the built-in ones field by field', () => {
  const cfg = mergeProgram(DEFAULT_PROGRAM, {driver: {android: {enabled: false}}, customer: {ios: {publicLink: 'https://testflight.apple.com/join/abc'}}});
  assert.equal(planFor(cfg, 'driver', 'android').enabled, false);
  assert.equal(planFor(cfg, 'driver', 'ios').enabled, true);
  const c = planFor(cfg, 'customer', 'ios');
  assert.deepEqual([c.next, c.redirect, c.betaGroupId], ['testflight_link', 'https://testflight.apple.com/join/abc', '7608f918-e490-4c41-a16f-f0db6d0c8453']);
  assert.equal(planFor(mergeProgram(DEFAULT_PROGRAM, 'junk'), 'partner', 'android').enabled, true);
});
