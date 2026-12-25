/**
 * Per-user request limits.
 *
 * Without them, one account (or a script holding a stolen ID token) could
 * use up the project's whole free Gemini quota for everyone. Each user gets
 * their own counter object, so limits are exact and need no shared lock.
 */

/** The storage the limiter needs; a Durable Object's SQLite in production. */
export interface CounterStore {
  /** Adds one to `key` and returns the new count. */
  increment(key: string): number;
  /** Deletes counters whose key starts with `prefix` and sorts before `before`. */
  prune(prefix: string, before: string): void;
}

export interface Limits {
  daily: number;
  perMinute: number;
}

export type QuotaResult =
  | { allowed: true; usedToday: number }
  | { allowed: false; reason: "minute" | "daily" };

/** How many days of daily counters to keep, for support questions. */
const KEEP_DAYS = 7;

/**
 * Counts one request against the per-minute and daily limits.
 *
 * The minute counter is checked first and a request blocked there doesn't
 * count against the day, so a burst of retries can't lock a user out until
 * tomorrow.
 */
export function consumeQuota(store: CounterStore, limits: Limits, now: Date): QuotaResult {
  const iso = now.toISOString();
  const minuteKey = `m:${iso.slice(0, 16)}`; // m:YYYY-MM-DDTHH:MM (UTC)
  const dayKey = `d:${iso.slice(0, 10)}`; // d:YYYY-MM-DD (UTC)

  // Old minute buckets are useless once the minute has passed.
  store.prune("m:", minuteKey);
  if (store.increment(minuteKey) > limits.perMinute) {
    return { allowed: false, reason: "minute" };
  }

  const cutoff = new Date(now.getTime() - KEEP_DAYS * 86_400_000).toISOString().slice(0, 10);
  store.prune("d:", `d:${cutoff}`);
  const usedToday = store.increment(dayKey);
  if (usedToday > limits.daily) {
    return { allowed: false, reason: "daily" };
  }
  return { allowed: true, usedToday };
}

/** Parses a positive integer from a Worker variable, with a fallback. */
export function readLimit(value: string | undefined, fallback: number): number {
  const parsed = Number.parseInt(value ?? "", 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}
