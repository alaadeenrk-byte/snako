type DocumentData = Record<string, unknown>;

export function isEligiblePublicAccount(
  user: DocumentData,
  expectedType: 'driver' | 'restaurant',
): boolean {
  return (
    user.userType === expectedType &&
    user.isApproved === true &&
    user.isActive !== false
  );
}

export function toPublicDriverProfile(
  id: string,
  driver: DocumentData,
): DocumentData | null {
  if (driver.isVerified !== true || driver.isActive !== true) return null;
  const name = nonEmptyString(driver.name);
  if (!name) return null;

  return {
    id,
    name,
    profileImageUrl: optionalString(driver.profileImageUrl),
    vehicleType: optionalString(driver.vehicleType),
    rating: finiteNumber(driver.rating),
    totalDeliveries: nonNegativeInteger(driver.totalDeliveries),
    isVerified: true,
  };
}

export function toPublicRestaurantProfile(
  id: string,
  restaurant: DocumentData,
): DocumentData | null {
  const name = nonEmptyString(restaurant.name);
  if (!name) return null;

  return {
    id,
    name,
    description: optionalString(restaurant.description),
    address: optionalString(restaurant.address),
    imageUrl: optionalString(restaurant.imageUrl),
    isOpen: restaurant.isOpen === true,
    rating: finiteNumber(restaurant.rating),
    reviewCount: nonNegativeInteger(restaurant.reviewCount),
    deliveryFee: finiteNumber(restaurant.deliveryFee),
    estimatedDeliveryTime: nonNegativeInteger(
      restaurant.estimatedDeliveryTime,
    ),
    categories: stringArray(restaurant.categories),
  };
}

export function toPublicMenuItem(
  id: string,
  menuItem: DocumentData,
): DocumentData | null {
  const restaurantId = nonEmptyString(menuItem.restaurantId);
  const name = nonEmptyString(menuItem.name);
  if (!restaurantId || !name) return null;

  return {
    id,
    restaurantId,
    name,
    description: optionalString(menuItem.description),
    price: finiteNumber(menuItem.price),
    imageUrl: optionalString(menuItem.imageUrl),
    categories: stringArray(menuItem.categories),
    isAvailable: menuItem.isAvailable === true,
    rating: finiteNumber(menuItem.rating),
    reviewCount: nonNegativeInteger(menuItem.reviewCount),
  };
}

function nonEmptyString(value: unknown): string | null {
  return typeof value === 'string' && value.trim() ? value.trim() : null;
}

function optionalString(value: unknown): string {
  return typeof value === 'string' ? value : '';
}

function finiteNumber(value: unknown): number {
  const number = typeof value === 'number' ? value : Number(value);
  return Number.isFinite(number) ? number : 0;
}

function nonNegativeInteger(value: unknown): number {
  return Math.max(0, Math.trunc(finiteNumber(value)));
}

function stringArray(value: unknown): string[] {
  return Array.isArray(value)
    ? value.filter((item): item is string => typeof item === 'string')
    : [];
}
