// Weekly opening hours, mirrored from packages/shared_models opening_hours.dart.
// Times are "HH:mm" in Algeria time (UTC+1, no daylight saving). A close time
// at or before the open time runs past midnight.

export interface DayHours {
  closed?: boolean;
  open?: string;
  close?: string;
}

export type WeeklyHours = Partial<Record<string, DayHours>>;

const DAY_KEYS = ['sun', 'mon', 'tue', 'wed', 'thu', 'fri', 'sat'];
const TIME = /^([01]\d|2[0-3]):[0-5]\d$/;

function minutes(time: string | undefined, fallback: string): number {
  const value = time && TIME.test(time) ? time : fallback;
  const [h, m] = value.split(':').map(Number);
  return h * 60 + m;
}

/** Algeria wall-clock day and minutes since midnight for an instant. */
export function algeriaClock(instant: Date): {day: number; minutes: number} {
  const local = new Date(instant.getTime() + 60 * 60 * 1000);
  return {
    day: local.getUTCDay(),
    minutes: local.getUTCHours() * 60 + local.getUTCMinutes(),
  };
}

/** Whether the schedule says the store is open at [instant]. */
export function isOpenAt(hours: WeeklyHours, instant: Date): boolean {
  const {day, minutes: now} = algeriaClock(instant);
  const today = hours[DAY_KEYS[day]];
  if (today && !today.closed) {
    const open = minutes(today.open, '09:00');
    const close = minutes(today.close, '23:00');
    if (close <= open ? now >= open : now >= open && now < close) return true;
  }
  const yesterday = hours[DAY_KEYS[(day + 6) % 7]];
  if (yesterday && !yesterday.closed) {
    const open = minutes(yesterday.open, '09:00');
    const close = minutes(yesterday.close, '23:00');
    if (close <= open && now < close) return true;
  }
  return false;
}

/**
 * Whether a driver wants to take orders at [instant], mirrored from Driver.
 * wantsToWork in shared_models: in scheduled mode by the work hours unless a
 * manual choice is still running, otherwise until they switch off by hand.
 */
export function driverWantsToWork(
  driver: {
    availabilityMode?: unknown;
    workHours?: unknown;
    manualOffline?: unknown;
    overrideOnline?: unknown;
    overrideUntil?: unknown;
  },
  instant: Date,
): boolean {
  const hours = driver.workHours;
  if (driver.availabilityMode === 'scheduled' && hours && typeof hours === 'object') {
    const until = driver.overrideUntil as {toMillis?: () => number} | undefined;
    if (
      typeof driver.overrideOnline === 'boolean' &&
      typeof until?.toMillis === 'function' &&
      until.toMillis() > instant.getTime()
    ) {
      return driver.overrideOnline;
    }
    return isOpenAt(hours as WeeklyHours, instant);
  }
  return driver.manualOffline !== true;
}

/**
 * Whether a store should be open now: never while Snako has suspended it
 * (three unanswered orders in a day) or during an emergency closure;
 * otherwise by its schedule, or by its manual switch when it has none.
 */
export function shouldBeOpen(
  store: {
    isOpen?: unknown;
    scheduleEnabled?: unknown;
    emergencyClosed?: unknown;
    openingHours?: unknown;
    temporaryClosureUntil?: unknown;
  },
  instant: Date,
): boolean {
  const suspendedUntil = store.temporaryClosureUntil as {toMillis?: () => number} | undefined;
  if (typeof suspendedUntil?.toMillis === 'function' && suspendedUntil.toMillis() > instant.getTime()) {
    return false;
  }
  if (store.emergencyClosed === true) return false;
  if (store.scheduleEnabled === true && store.openingHours && typeof store.openingHours === 'object') {
    return isOpenAt(store.openingHours as WeeklyHours, instant);
  }
  return store.isOpen !== false;
}
