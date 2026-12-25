/**
 * ThinkBOT Cloud Functions.
 *
 * `chat` is the only way the app reaches Gemini when built with
 * AI_BACKEND=functions. The Gemini key lives in Secret Manager
 * (`firebase functions:secrets:set GEMINI_API_KEY`) and is only ever read
 * here, on the server.
 */
import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { logger } from "firebase-functions";
import { defineInt, defineSecret, defineString } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";

import { GeminiUnavailableError, generateText } from "./gemini.js";
import { ASSISTANT_PROMPT, TITLE_PROMPT } from "./prompts.js";
import { CounterStore, enforceDailyLimit } from "./rateLimit.js";
import { InvalidRequestError, parseChatRequest } from "./validation.js";

initializeApp();

const geminiApiKey = defineSecret("GEMINI_API_KEY");
// Comma-separated, first is preferred. Change without a code edit via
// functions/.env (GEMINI_MODELS=...) when Google retires a model.
const geminiModels = defineString("GEMINI_MODELS", {
  default: "gemini-2.5-flash,gemini-2.5-flash-lite",
});
const dailyLimit = defineInt("DAILY_MESSAGE_LIMIT", { default: 150 });

/** Firestore-backed counter; lives outside user-readable paths. */
const firestoreCounters: CounterStore = {
  async increment(path) {
    const ref = getFirestore().doc(path);
    return getFirestore().runTransaction(async (tx) => {
      const snapshot = await tx.get(ref);
      const next = ((snapshot.get("count") as number | undefined) ?? 0) + 1;
      tx.set(
        ref,
        { count: next, updatedAt: FieldValue.serverTimestamp() },
        { merge: true },
      );
      return next;
    });
  },
};

export const chat = onCall(
  {
    secrets: [geminiApiKey],
    region: "us-central1",
    timeoutSeconds: 60,
    memory: "256MiB",
    // Hard ceiling on parallel instances: a runaway client can't scale the
    // bill without limit.
    maxInstances: 10,
    // Turn on once App Check (Play Integrity) is set up for the Android app.
    enforceAppCheck: false,
  },
  async (request) => {
    // Only signed-in Firebase users may spend the project's AI quota.
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Please sign in to chat.");
    }

    const { mode, messages } = parseOrReject(request.data);
    await enforceDailyLimit(firestoreCounters, uid, dailyLimit.value());

    const isTitle = mode === "title";
    try {
      const text = await generateText({
        apiKey: geminiApiKey.value(),
        models: geminiModels
          .value()
          .split(",")
          .map((model) => model.trim())
          .filter(Boolean),
        systemPrompt: isTitle ? TITLE_PROMPT : ASSISTANT_PROMPT,
        // Titles only need the opening message.
        messages: isTitle ? messages.slice(0, 1) : messages,
        temperature: isTitle ? 0.4 : 0.9,
        // Gemini 2.5 spends part of the budget on internal reasoning, so even
        // a short title needs headroom to come back non-empty.
        maxOutputTokens: isTitle ? 256 : 4096,
      });
      return { text };
    } catch (error) {
      // Log details for us; send the app a generic, retryable error.
      logger.error("Gemini request failed", { uid, mode, error: String(error) });
      if (error instanceof GeminiUnavailableError) {
        throw new HttpsError(
          "unavailable",
          "The AI is busy right now. Please try again in a moment.",
        );
      }
      throw new HttpsError("internal", "Could not get a reply.");
    }
  },
);

/** Validates the payload, turning bad input into the callable's 400. */
function parseOrReject(data: unknown) {
  try {
    return parseChatRequest(data);
  } catch (error) {
    if (error instanceof InvalidRequestError) {
      throw new HttpsError("invalid-argument", error.message);
    }
    throw error;
  }
}
