export function requiredQualifyingRestaurants(approvedRestaurantCount: number) {
  if (!Number.isInteger(approvedRestaurantCount) || approvedRestaurantCount < 0) {
    throw new RangeError('approvedRestaurantCount must be a non-negative integer.');
  }
  return Math.ceil(approvedRestaurantCount * 0.7);
}

export function isQualifyingRestaurantDay(
  approvedRestaurantCount: number,
  ordersByRestaurant: ReadonlyMap<string, number>,
) {
  if (approvedRestaurantCount < 1) return false;
  const required = requiredQualifyingRestaurants(approvedRestaurantCount);
  const qualifying = [...ordersByRestaurant.values()].filter(
    (count) => count >= 10,
  ).length;
  return qualifying >= required;
}

export function shouldNotifyAdmin(
  qualifyingDays: readonly string[],
  day: string,
  dayQualifies: boolean,
) {
  return dayQualifies && new Set([...qualifyingDays, day]).size >= 7;
}
