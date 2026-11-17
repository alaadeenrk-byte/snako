// Seeds the LOCAL Firebase emulators (never production) with a test store for
// trying the cashier mode (Mode Caisse): an approved partner in the pilot
// (posEnabled), a small menu and one Snako order already in the kitchen.
//
//   node scripts/seed_pos_emulator.cjs            (Firestore emulator on 8085)
//   FIRESTORE_PORT=8080 node scripts/seed_pos_emulator.cjs
//
// Then sign in to the partner app built with
//   --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=FIRESTORE_EMULATOR_PORT=8085
// using the emulator-only account below.

const PROJECT = 'food-delivery-mvp-2026';
const AUTH = 'http://localhost:9099';
const FIRESTORE = `http://localhost:${process.env.FIRESTORE_PORT || 8085}`;

// Emulator-only test account.
const TEST_EMAIL = 'caisse.test@snako.test';
const TEST_PASSWORD = 'caisse-test-2026';

const now = new Date();
const ts = (date) => ({timestampValue: date.toISOString()});
const str = (s) => ({stringValue: s});
const num = (n) => (Number.isInteger(n) ? {integerValue: String(n)} : {doubleValue: n});
const bool = (b) => ({booleanValue: b});
const geo = (lat, lng) => ({geoPointValue: {latitude: lat, longitude: lng}});
const arr = (values) => ({arrayValue: {values}});
const map = (fields) => ({mapValue: {fields}});

async function call(url, options) {
  const res = await fetch(url, options);
  const body = await res.text();
  if (!res.ok) throw new Error(`${res.status} ${url}\n${body}`);
  return body ? JSON.parse(body) : {};
}

async function testUser() {
  const key = 'fake-api-key';
  const request = (action) =>
    call(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:${action}?key=${key}`, {
      method: 'POST',
      headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({email: TEST_EMAIL, password: TEST_PASSWORD, returnSecureToken: true}),
    });
  try {
    return (await request('signUp')).localId;
  } catch (error) {
    if (!String(error.message).includes('EMAIL_EXISTS')) throw error;
    return (await request('signInWithPassword')).localId;
  }
}

async function put(path, fields) {
  await call(`${FIRESTORE}/v1/projects/${PROJECT}/databases/(default)/documents/${path}`, {
    method: 'PATCH',
    headers: {'Content-Type': 'application/json', Authorization: 'Bearer owner'},
    body: JSON.stringify({fields}),
  });
}

async function main() {
  const uid = await testUser();
  await put(`users/${uid}`, {
    email: str(TEST_EMAIL),
    name: str('Snako Test Fast Food'),
    phone: str('0555123456'),
    userType: str('restaurant'),
    isApproved: bool(true),
    isActive: bool(true),
    permissionSetupComplete: bool(true),
    createdAt: ts(now),
    updatedAt: ts(now),
  });
  await put(`restaurants/${uid}`, {
    name: str('Snako Test Fast Food'),
    description: str('Store used to test the cashier mode'),
    address: str('Alger Centre'),
    phone: str('0555123456'),
    ownerId: str(uid),
    isOpen: bool(true),
    posEnabled: bool(true),
    location: geo(36.7538, 3.0588),
    rating: num(0),
    reviewCount: num(0),
    createdAt: ts(now),
    updatedAt: ts(now),
  });
  const menu = [
    ['tacos-poulet', 'Tacos poulet', 400, 'Tacos', 120],
    ['tacos-viande', 'Tacos viande', 500, 'Tacos', 80],
    ['tacos-mixte', 'Tacos mixte', 550, 'Tacos', 30],
    ['pizza-4f', 'Pizza 4 fromages', 700, 'Pizza', 60],
    ['pizza-thon', 'Pizza thon', 650, 'Pizza', 20],
    ['sandwich-kebab', 'Sandwich kebab', 350, 'Sandwich', 90],
    ['frites', 'Frites', 150, 'Extras', 150],
    ['coca', 'Coca 33cl', 100, 'Boissons', 110],
    ['hamoud', 'Hamoud Boualem', 80, 'Boissons', 40],
  ];
  for (const [id, name, price, category, count] of menu) {
    await put(`menuItems/${uid}-${id}`, {
      restaurantId: str(uid),
      name: str(name),
      description: str(''),
      price: num(price),
      deliveryFee: num(0),
      categories: arr([str(category)]),
      isAvailable: bool(true),
      orderCount: num(count),
      preparationTime: num(10),
      allergens: arr([]),
      rating: num(0),
      reviewCount: num(0),
      createdAt: ts(now),
      updatedAt: ts(now),
    });
  }
  const placed = new Date(now.getTime() - 6 * 60 * 1000);
  const item = (id, name, price, quantity, note) =>
    map({
      menuItemId: str(`${uid}-${id}`),
      restaurantId: str(uid),
      name: str(name),
      price: num(price),
      deliveryFee: num(0),
      quantity: num(quantity),
      customizations: arr([]),
      ...(note ? {specialInstructions: str(note)} : {}),
    });
  await put('orders/pos-test-online-1', {
    customerId: str('test-customer'),
    restaurantId: str(uid),
    customerName: str('Test customer'),
    items: arr([item('tacos-poulet', 'Tacos poulet', 400, 2), item('frites', 'Frites', 150, 1, 'bla mayo')]),
    subtotal: num(950),
    deliveryFee: num(200),
    tax: num(0),
    total: num(1150),
    status: str('confirmed'),
    paymentStatus: str('pending'),
    paymentMethod: str('cash'),
    deliveryAddress: str('Bab Ezzouar'),
    deliveryLocation: geo(36.72, 3.18),
    estimatedDeliveryTime: ts(new Date(now.getTime() + 30 * 60 * 1000)),
    createdAt: ts(placed),
    updatedAt: ts(placed),
  });
  console.log(`Seeded test store ${uid} with ${menu.length} dishes and 1 Snako order.`);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
