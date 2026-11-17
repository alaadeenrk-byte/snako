const test = require('node:test');
const assert = require('node:assert/strict');
const {
  isEligiblePublicAccount,
  toPublicDriverProfile,
  toPublicMenuItem,
  toPublicRestaurantProfile,
} = require('../lib/public_profiles.js');
const {
  escapeHtml,
  renderPublicSharePage,
} = require('../lib/public_share_page.js');

test('social landing pages expose escaped Open Graph and Twitter metadata', () => {
  const html = renderPublicSharePage({
    title: 'Cafe <script>',
    description: 'Good food & good people',
    imageUrl: 'https://example.com/image.jpg',
    canonicalUrl: 'https://example.com/share?type=restaurant',
    appUrl: 'https://example.com/share-view?type=restaurant',
    content: '<h1>Cafe</h1>',
  });

  assert.match(html, /property="og:title" content="Cafe &lt;script&gt; \| Snako"/);
  assert.match(html, /name="twitter:card" content="summary_large_image"/);
  assert.match(html, /Good food &amp; good people/);
  assert.match(html, /href="https:\/\/example\.com\/share-view\?type=restaurant"/);
  assert.equal(escapeHtml(`&<>"'`), '&amp;&lt;&gt;&quot;&#39;');
});

test('only approved active driver and restaurant accounts can publish profiles', () => {
  assert.equal(
    isEligiblePublicAccount(
      {userType: 'driver', isApproved: true, isActive: true},
      'driver',
    ),
    true,
  );
  assert.equal(
    isEligiblePublicAccount(
      {userType: 'restaurant', isApproved: false, isActive: true},
      'restaurant',
    ),
    false,
  );
  assert.equal(
    isEligiblePublicAccount(
      {userType: 'restaurant', isApproved: true, isActive: false},
      'restaurant',
    ),
    false,
  );
});

test('public driver profiles contain only approved, safe fields', () => {
  const profile = toPublicDriverProfile('driver-1', {
    name: 'Sam Driver',
    profileImageUrl: 'https://example.com/profile.jpg',
    vehicleType: 'Motorcycle',
    rating: 4.8,
    totalDeliveries: 150,
    isVerified: true,
    isActive: true,
    phone: '+213555000000',
    email: 'private@example.com',
    licenseNumber: 'PRIVATE-LICENSE',
    currentLocation: {latitude: 1, longitude: 2},
  });

  assert.deepEqual(profile, {
    id: 'driver-1',
    name: 'Sam Driver',
    profileImageUrl: 'https://example.com/profile.jpg',
    vehicleType: 'Motorcycle',
    rating: 4.8,
    totalDeliveries: 150,
    isVerified: true,
  });
  assert.equal(
    toPublicDriverProfile('driver-1', {
      name: 'Pending Driver',
      isVerified: false,
      isActive: true,
    }),
    null,
  );
});

test('public restaurant projection omits owner contact and internal fields', () => {
  const profile = toPublicRestaurantProfile('restaurant-1', {
    name: 'Cafe',
    description: 'Local food',
    address: 'Algiers',
    imageUrl: 'https://example.com/cafe.jpg',
    rating: 4.5,
    reviewCount: 9,
    isOpen: true,
    ownerId: 'owner-1',
    email: 'private@example.com',
    phone: '+213555000000',
  });

  assert.equal(profile.name, 'Cafe');
  assert.equal(profile.ownerId, undefined);
  assert.equal(profile.email, undefined);
  assert.equal(profile.phone, undefined);
});

test('public menu projection validates owner and item name', () => {
  assert.deepEqual(
    toPublicMenuItem('dish-1', {
      restaurantId: 'restaurant-1',
      name: 'Chakchouka',
      price: 700,
      isAvailable: true,
      allergens: ['private-extra'],
    }),
    {
      id: 'dish-1',
      restaurantId: 'restaurant-1',
      name: 'Chakchouka',
      description: '',
      price: 700,
      imageUrl: '',
      categories: [],
      isAvailable: true,
      rating: 0,
      reviewCount: 0,
    },
  );
  assert.equal(toPublicMenuItem('dish-1', {name: 'Missing owner'}), null);
});
