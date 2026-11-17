export const STORE_RESPONSE_WINDOW_MS = 5 * 60_000;
export const STORE_RESPONSE_REMINDER_INTERVAL_MS = 30_000;

export function nextStoreResponseTask(startedAtMillis: number, currentReminder: number) {
  const reminderNumber = currentReminder + 1;
  const scheduleAtMillis =
    startedAtMillis + reminderNumber * STORE_RESPONSE_REMINDER_INTERVAL_MS;
  const deadlineMillis = startedAtMillis + STORE_RESPONSE_WINDOW_MS;
  return {
    reminderNumber,
    scheduleAtMillis,
    action: scheduleAtMillis >= deadlineMillis ? 'timeout' as const : 'remind' as const,
  };
}

/** Daily miss counts follow Algeria's local calendar day (UTC+1, no DST). */
export function algeriaDayKey(date: Date): string {
  const local = new Date(date.getTime() + 60 * 60 * 1000);
  return `${local.getUTCFullYear()}-${String(local.getUTCMonth() + 1).padStart(2, '0')}-${String(local.getUTCDate()).padStart(2, '0')}`;
}

export function nextMissedOrderCount(previousDay: string | undefined, previousCount: number, today: string): number {
  return previousDay === today ? previousCount + 1 : 1;
}
