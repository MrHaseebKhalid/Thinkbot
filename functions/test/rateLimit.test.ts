import { describe, expect, it } from "vitest";

import { CounterStore, enforceDailyLimit } from "../src/rateLimit.js";

function memoryStore(): CounterStore & { counts: Map<string, number> } {
  const counts = new Map<string, number>();
  return {
    counts,
    async increment(path) {
      const next = (counts.get(path) ?? 0) + 1;
      counts.set(path, next);
      return next;
    },
  };
}

describe("enforceDailyLimit", () => {
  const day = new Date("2026-12-23T10:00:00Z");

  it("allows requests up to the limit, then refuses", async () => {
    const store = memoryStore();
    await enforceDailyLimit(store, "u1", 2, day);
    await enforceDailyLimit(store, "u1", 2, day);
    await expect(enforceDailyLimit(store, "u1", 2, day)).rejects.toThrow(/Daily message limit/);
  });

  it("counts per user and per UTC day", async () => {
    const store = memoryStore();
    await enforceDailyLimit(store, "u1", 1, day);
    await enforceDailyLimit(store, "u2", 1, day);
    await enforceDailyLimit(store, "u1", 1, new Date("2026-12-24T00:00:01Z"));
    expect([...store.counts.keys()].sort()).toEqual([
      "usage/u1/days/2026-12-23",
      "usage/u1/days/2026-12-24",
      "usage/u2/days/2026-12-23",
    ]);
  });
});
