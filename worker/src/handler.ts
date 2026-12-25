/**
 * HTTP handling for the ThinkBOT AI gateway, kept free of Cloudflare
 * bindings so every branch can be unit-tested with fakes.
 *
 * Contract (mirrors the `chat` Cloud Function):
 *   POST /chat
 *   Authorization: Bearer <Firebase ID token>
 *   { "mode": "reply" | "title", "messages": [{ "role", "content" }] }
 *   -> 200 { "text": "..." }
 *   -> 4xx/5xx { "error": { "code": "...", "message": "..." } }
 */
import { GeminiUnavailableError, type GenerateOptions } from "../../functions/src/gemini.js";
import { ASSISTANT_PROMPT, TITLE_PROMPT } from "../../functions/src/prompts.js";
import { InvalidRequestError, parseChatRequest } from "../../functions/src/validation.js";
import { AuthError, type FirebaseClaims } from "./auth.js";
import type { QuotaResult } from "./limits.js";

/** Requests above this size are rejected before parsing. */
export const MAX_BODY_BYTES = 100_000;

export interface Dependencies {
  /** Verifies a Firebase ID token and returns its claims. */
  verifyToken(token: string): Promise<FirebaseClaims>;
  /** Counts one request for `uid` against its limits. */
  consumeQuota(uid: string): Promise<QuotaResult>;
  /** Calls Gemini; `apiKey` is filled in by the handler. */
  generate(options: Omit<GenerateOptions, "apiKey">): Promise<string>;
  /** Whether the Gemini key secret is set. */
  hasApiKey: boolean;
  models: string[];
  log?: (message: string, details: Record<string, unknown>) => void;
}

type ErrorCode =
  | "not-found"
  | "method-not-allowed"
  | "unauthenticated"
  | "unverified"
  | "invalid-argument"
  | "too-large"
  | "rate-limited"
  | "daily-limit"
  | "not-configured"
  | "unavailable"
  | "internal";

function json(status: number, body: unknown, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      // Replies are personal; no cache anywhere should keep them.
      "Cache-Control": "no-store",
      "X-Content-Type-Options": "nosniff",
      ...extraHeaders,
    },
  });
}

function fail(status: number, code: ErrorCode, message: string, headers?: Record<string, string>) {
  return json(status, { error: { code, message } }, headers);
}

export async function handleRequest(request: Request, deps: Dependencies): Promise<Response> {
  const { pathname } = new URL(request.url);

  if (pathname === "/" && request.method === "GET") {
    // Health check; reveals nothing about configuration.
    return json(200, { service: "thinkbot-ai", ok: true });
  }
  if (pathname !== "/chat") return fail(404, "not-found", "Not found.");
  if (request.method !== "POST") {
    return fail(405, "method-not-allowed", "Use POST.", { Allow: "POST" });
  }

  // 1. Who is asking? Only signed-in, verified ThinkBOT users may spend the
  //    project's AI quota.
  const header = request.headers.get("Authorization") ?? "";
  const token = header.startsWith("Bearer ") ? header.slice(7).trim() : "";
  if (!token) return fail(401, "unauthenticated", "Please sign in to chat.");

  let claims: FirebaseClaims;
  try {
    claims = await deps.verifyToken(token);
  } catch (error) {
    if (error instanceof AuthError) {
      return fail(401, "unauthenticated", "Your session has expired. Please sign in again.");
    }
    deps.log?.("Token verification failed", { error: String(error) });
    return fail(503, "unavailable", "Sign-in check is unavailable. Please try again.");
  }
  if (claims.email_verified !== true) {
    return fail(403, "unverified", "Please verify your email address to start chatting.");
  }

  // 2. Is the request well-formed and reasonably small?
  const declared = Number(request.headers.get("Content-Length") ?? "0");
  if (declared > MAX_BODY_BYTES) return fail(413, "too-large", "Message is too large.");
  const raw = await request.text();
  if (raw.length > MAX_BODY_BYTES) return fail(413, "too-large", "Message is too large.");

  let parsed: ReturnType<typeof parseChatRequest>;
  try {
    parsed = parseChatRequest(JSON.parse(raw));
  } catch (error) {
    const message =
      error instanceof InvalidRequestError ? error.message : "Request body must be JSON.";
    return fail(400, "invalid-argument", message);
  }

  if (!deps.hasApiKey) {
    return fail(503, "not-configured", "AI replies aren't switched on for this server yet.");
  }

  // 3. Is this user within their limits? Checked after validation so a
  //    malformed request doesn't use up the user's allowance.
  const quota = await deps.consumeQuota(claims.sub);
  if (!quota.allowed) {
    return quota.reason === "minute"
      ? fail(429, "rate-limited", "You're sending messages too fast. Wait a minute and try again.", {
          "Retry-After": "60",
        })
      : fail(429, "daily-limit", "Daily message limit reached. Please try again tomorrow.");
  }

  // 4. Ask Gemini. Prompts live on the server, never in the request.
  const isTitle = parsed.mode === "title";
  try {
    const text = await deps.generate({
      models: deps.models,
      systemPrompt: isTitle ? TITLE_PROMPT : ASSISTANT_PROMPT,
      messages: isTitle ? parsed.messages.slice(0, 1) : parsed.messages,
      temperature: isTitle ? 0.4 : 0.9,
      // Gemini 2.5 spends part of the budget on reasoning, so titles still
      // need headroom to come back non-empty.
      maxOutputTokens: isTitle ? 256 : 4096,
    });
    return json(200, { text });
  } catch (error) {
    // Log the failure for us, never the user's messages.
    deps.log?.("Gemini request failed", { uid: claims.sub, mode: parsed.mode, error: String(error) });
    if (error instanceof GeminiUnavailableError) {
      return fail(503, "unavailable", "The AI is busy right now. Please try again in a moment.");
    }
    return fail(500, "internal", "Could not get a reply.");
  }
}
