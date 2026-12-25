/**
 * ThinkBOT AI gateway on Cloudflare Workers (free plan).
 *
 * Why this exists: Firebase AI Logic now requires App Check, which needs
 * Google Play to verify the app, and the Cloud Function needs the paid
 * Blaze plan. This Worker gives APKs installed from GitHub the same
 * protections for free: the Gemini key stays a Worker secret, every request
 * needs a verified Firebase sign-in, and each user has their own limits.
 */
import { DurableObject } from "cloudflare:workers";

import { generateText } from "../../functions/src/gemini.js";
import { verifyFirebaseIdToken } from "./auth.js";
import { handleRequest } from "./handler.js";
import { type CounterStore, consumeQuota, type Limits, type QuotaResult, readLimit } from "./limits.js";

export interface Env {
  /** Secret: `npx wrangler secret put GEMINI_API_KEY`. */
  GEMINI_API_KEY?: string;
  FIREBASE_PROJECT_ID: string;
  GEMINI_MODELS?: string;
  DAILY_MESSAGE_LIMIT?: string;
  PER_MINUTE_LIMIT?: string;
  USAGE: DurableObjectNamespace<UsageCounter>;
}

/** One instance per user; its SQLite table holds that user's counters. */
export class UsageCounter extends DurableObject<Env> implements CounterStore {
  private readonly sql: SqlStorage;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec(
      "CREATE TABLE IF NOT EXISTS counters (key TEXT PRIMARY KEY, count INTEGER NOT NULL)",
    );
  }

  increment(key: string): number {
    const row = this.sql
      .exec<{ count: number }>(
        "INSERT INTO counters (key, count) VALUES (?, 1) " +
          "ON CONFLICT(key) DO UPDATE SET count = count + 1 RETURNING count",
        key,
      )
      .one();
    return row.count;
  }

  prune(prefix: string, before: string): void {
    this.sql.exec("DELETE FROM counters WHERE key LIKE ? AND key < ?", `${prefix}%`, before);
  }

  /** RPC entry point used by the Worker. */
  consume(limits: Limits, nowIso: string): QuotaResult {
    return consumeQuota(this, limits, new Date(nowIso));
  }
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const limits: Limits = {
      daily: readLimit(env.DAILY_MESSAGE_LIMIT, 100),
      perMinute: readLimit(env.PER_MINUTE_LIMIT, 10),
    };
    return handleRequest(request, {
      verifyToken: (token) => verifyFirebaseIdToken(token, { projectId: env.FIREBASE_PROJECT_ID }),
      consumeQuota: (uid) =>
        env.USAGE.get(env.USAGE.idFromName(uid)).consume(limits, new Date().toISOString()),
      generate: (options) => generateText({ ...options, apiKey: env.GEMINI_API_KEY ?? "" }),
      hasApiKey: Boolean(env.GEMINI_API_KEY),
      models: (env.GEMINI_MODELS ?? "gemini-2.5-flash,gemini-2.5-flash-lite")
        .split(",")
        .map((model) => model.trim())
        .filter(Boolean),
      log: (message, details) => console.error(message, details),
    });
  },
} satisfies ExportedHandler<Env>;
