// Which drivers hear about an order the store sends to "all nearby drivers".
// Pure logic, kept apart from Firebase so it can be tested on its own.

export interface LatLng {
  lat: number;
  lng: number;
}

export interface DriverCandidate {
  id: string;
  /** Live position from driver_locations, with when it was recorded. */
  live?: LatLng & {atMillis: number};
  /** Last position saved on the driver's profile. */
  saved?: LatLng;
}

/** A live position older than this is not trusted; the saved one is used. */
export const LIVE_LOCATION_MAX_AGE_MS = 30 * 60_000;
/** First search radius, then the wider one when nobody is that close. */
export const BROADCAST_RADII_KM = [5, 10] as const;

export function distanceKm(a: LatLng, b: LatLng): number {
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(b.lat - a.lat);
  const dLng = toRad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(toRad(a.lat)) * Math.cos(toRad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 6371 * 2 * Math.asin(Math.min(1, Math.sqrt(h)));
}

function isValid(point: LatLng | undefined): point is LatLng {
  return !!point && Number.isFinite(point.lat) && Number.isFinite(point.lng) &&
    !(point.lat === 0 && point.lng === 0) &&
    Math.abs(point.lat) <= 90 && Math.abs(point.lng) <= 180;
}

/** Where a driver is now: a recent live position, else the saved one. */
export function driverPosition(driver: DriverCandidate, nowMillis: number): LatLng | null {
  if (driver.live && isValid(driver.live) && nowMillis - driver.live.atMillis <= LIVE_LOCATION_MAX_AGE_MS) {
    return {lat: driver.live.lat, lng: driver.live.lng};
  }
  return isValid(driver.saved) ? driver.saved : null;
}

/**
 * The drivers to alert, nearest first, and the radius used: the 5 km circle,
 * or 10 km when nobody is within 5 km. Drivers with no known position are
 * left out.
 */
export function pickNearbyDrivers(
  store: LatLng,
  drivers: DriverCandidate[],
  nowMillis: number,
): {radiusKm: number; drivers: {id: string; km: number}[]} {
  const located = drivers
    .map((driver) => {
      const position = driverPosition(driver, nowMillis);
      return position ? {id: driver.id, km: distanceKm(store, position)} : null;
    })
    .filter((entry): entry is {id: string; km: number} => entry !== null)
    .sort((a, b) => a.km - b.km);
  for (const radiusKm of BROADCAST_RADII_KM) {
    const inside = located.filter((entry) => entry.km <= radiusKm);
    if (inside.length > 0) return {radiusKm, drivers: inside};
  }
  return {radiusKm: BROADCAST_RADII_KM[BROADCAST_RADII_KM.length - 1], drivers: []};
}
