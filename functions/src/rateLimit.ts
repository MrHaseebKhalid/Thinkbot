import { HttpsError } from "firebase-functions/v2/https";

/** The subset of Firestore the limiter needs, so tests can fake it. */
export interface CounterStore {
  /** Atomically increments the counter at `path` and returns the new value. */
  increment(path: string): Promise<number>;
}

/**
 * Caps how many AI requests one user can make per UTC day.
 *
 * Without a cap, one account (or a script using a stolen ID token) could
 * drain the whole project's Gemini quota or, on a paid plan, run up a bill.
 */
export async function enforceDailyLimit(
  store: CounterStore,
  uid: string,
  limit: number,
  now: Date = new Date(),
): Promise<number> {
  const day = now.toISOString().slice(0, 10); // YYYY-MM-DD in UTC
  const used = await store.increment(`usage/${uid}/days/${day}`);
  if (used > limit) {
    throw new HttpsError(
      "resource-exhausted",
      "Daily message limit reached. Please try again tomorrow.",
    );
  }
  return used;
}
