import { describe, expect, it } from "vitest";

import { type CounterStore, consumeQuota, readLimit } from "../src/limits.js";

/** In-memory stand-in for the Durable Object's SQLite table. */
class MemoryStore implements CounterStore {
  readonly counts = new Map<string, number>();
  increment(key: string): number {
    const next = (this.counts.get(key) ?? 0) + 1;
    this.counts.set(key, next);
    return next;
  }
  prune(prefix: string, before: string): void {
    for (const key of [...this.counts.keys()]) {
      if (key.startsWith(prefix) && key < before) this.counts.delete(key);
    }
  }
}

const at = (iso: string) => new Date(iso);

describe("consumeQuota", () => {
  it("allows requests within both limits", () => {
    const store = new MemoryStore();
    const result = consumeQuota(store, { daily: 5, perMinute: 3 }, at("2026-12-25T10:00:00Z"));
    expect(result).toEqual({ allowed: true, usedToday: 1 });
  });

  it("blocks bursts without charging them to the day", () => {
    const store = new MemoryStore();
    const limits = { daily: 100, perMinute: 2 };
    const now = at("2026-12-25T10:00:30Z");
    consumeQuota(store, limits, now);
    consumeQuota(store, limits, now);
    expect(consumeQuota(store, limits, now)).toEqual({ allowed: false, reason: "minute" });
    expect(store.counts.get("d:2026-12-25")).toBe(2);
    // A new minute starts a fresh burst allowance.
    expect(consumeQuota(store, limits, at("2026-12-25T10:01:00Z")).allowed).toBe(true);
  });

  it("enforces the daily limit and resets the next UTC day", () => {
    const store = new MemoryStore();
    const limits = { daily: 2, perMinute: 100 };
    consumeQuota(store, limits, at("2026-12-25T08:00:00Z"));
    consumeQuota(store, limits, at("2026-12-25T09:00:00Z"));
    expect(consumeQuota(store, limits, at("2026-12-25T23:59:00Z"))).toEqual({
      allowed: false,
      reason: "daily",
    });
    expect(consumeQuota(store, limits, at("2026-12-26T00:00:00Z")).allowed).toBe(true);
  });

  it("prunes old minute buckets and day counters past the retention window", () => {
    const store = new MemoryStore();
    const limits = { daily: 100, perMinute: 100 };
    consumeQuota(store, limits, at("2026-12-01T10:00:00Z"));
    consumeQuota(store, limits, at("2026-12-25T10:05:00Z"));
    expect([...store.counts.keys()].sort()).toEqual(["d:2026-12-25", "m:2026-12-25T10:05"]);
  });
});

describe("readLimit", () => {
  it("parses positive integers and falls back otherwise", () => {
    expect(readLimit("25", 10)).toBe(25);
    expect(readLimit(undefined, 10)).toBe(10);
    expect(readLimit("0", 10)).toBe(10);
    expect(readLimit("lots", 10)).toBe(10);
  });
});
