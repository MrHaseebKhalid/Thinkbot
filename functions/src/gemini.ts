import { ChatTurn } from "./validation.js";

/** Minimal fetch signature, so tests can inject a fake. */
export type FetchLike = (
  url: string,
  init: { method: string; headers: Record<string, string>; body: string },
) => Promise<{ status: number; text(): Promise<string> }>;

export interface GenerateOptions {
  apiKey: string;
  /** Tried in order; the next one is used on quota or availability errors. */
  models: string[];
  systemPrompt: string;
  messages: ChatTurn[];
  temperature: number;
  maxOutputTokens: number;
  fetchImpl?: FetchLike;
  timeoutMs?: number;
}

/** A Gemini failure the caller should surface as a retryable error. */
export class GeminiUnavailableError extends Error {}

const ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models";

/**
 * Calls Gemini `generateContent` and returns the reply text.
 *
 * Falls through the model list on 429 (quota), 404 (model retired) and 5xx,
 * which keeps the app working on the free tier when one model's quota runs
 * out. Any other status is a bug on our side and fails fast.
 */
export async function generateText(options: GenerateOptions): Promise<string> {
  // Bound to globalThis: Cloudflare Workers throw "Illegal invocation" when
  // fetch is called detached from it (Node doesn't mind).
  const fetchImpl =
    options.fetchImpl ?? (globalThis.fetch.bind(globalThis) as unknown as FetchLike);
  const body = JSON.stringify(buildPayload(options));
  let lastStatus = 0;

  for (const model of options.models) {
    const response = await withTimeout(
      fetchImpl(`${ENDPOINT}/${encodeURIComponent(model)}:generateContent`, {
        method: "POST",
        // Header rather than ?key= so the secret never lands in URL logs.
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": options.apiKey,
        },
        body,
      }),
      options.timeoutMs ?? 45_000,
    );
    lastStatus = response.status;

    if (response.status === 200) {
      const text = extractText(JSON.parse(await response.text()));
      if (text) return text;
      continue; // Empty or blocked answer: give the next model a chance.
    }
    if (response.status === 429 || response.status === 404 || response.status >= 500) {
      continue;
    }
    throw new Error(`Gemini returned HTTP ${response.status} for ${model}`);
  }

  throw new GeminiUnavailableError(
    `No model produced a reply (last status ${lastStatus}).`,
  );
}

export function buildPayload(options: GenerateOptions): Record<string, unknown> {
  return {
    systemInstruction: { parts: [{ text: options.systemPrompt }] },
    contents: options.messages.map((turn) => ({
      role: turn.role === "assistant" ? "model" : "user",
      parts: [{ text: turn.content }],
    })),
    generationConfig: {
      temperature: options.temperature,
      maxOutputTokens: options.maxOutputTokens,
    },
  };
}

/** Joins the text parts of the first candidate, or returns null. */
export function extractText(data: unknown): string | null {
  const candidate = (data as { candidates?: unknown[] })?.candidates?.[0] as
    | { finishReason?: string; content?: { parts?: { text?: unknown }[] } }
    | undefined;
  if (!candidate) return null;
  if (candidate.finishReason === "SAFETY" || candidate.finishReason === "RECITATION") {
    return null;
  }
  const text = (candidate.content?.parts ?? [])
    .map((part) => (typeof part.text === "string" ? part.text : ""))
    .join("")
    .trim();
  return text.length > 0 ? text : null;
}

function withTimeout<T>(promise: Promise<T>, ms: number): Promise<T> {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new GeminiUnavailableError("Gemini timed out.")), ms);
    promise.then(
      (value) => {
        clearTimeout(timer);
        resolve(value);
      },
      (error) => {
        clearTimeout(timer);
        reject(error);
      },
    );
  });
}
