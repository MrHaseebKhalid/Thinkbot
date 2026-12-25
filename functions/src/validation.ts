/**
 * Request validation shared by every server entry point (the `chat` Cloud
 * Function and the Cloudflare Worker in `worker/`), so it stays free of any
 * framework imports. Each entry point maps [InvalidRequestError] to its own
 * "bad request" response.
 */

/** Thrown when client input is malformed; the message is safe to show. */
export class InvalidRequestError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "InvalidRequestError";
  }
}

/** One turn as the app sends it. */
export interface ChatTurn {
  role: "user" | "assistant";
  content: string;
}

/** What the `chat` callable accepts. */
export interface ChatRequest {
  /** `reply` answers the conversation; `title` names it. */
  mode: "reply" | "title";
  messages: ChatTurn[];
}

// Limits keep one request from burning the free Gemini quota or running up a
// bill. The app trims history to the most recent turns before sending.
export const LIMITS = {
  maxMessages: 40,
  maxMessageChars: 8_000,
  maxTotalChars: 48_000,
} as const;

/**
 * Checks untrusted client input and returns a typed request.
 * Throws [InvalidRequestError] with a short reason the app can log.
 */
export function parseChatRequest(data: unknown): ChatRequest {
  if (typeof data !== "object" || data === null) {
    throw invalid("Request body must be an object.");
  }
  const { mode = "reply", messages } = data as Record<string, unknown>;

  if (mode !== "reply" && mode !== "title") {
    throw invalid("mode must be 'reply' or 'title'.");
  }
  if (!Array.isArray(messages) || messages.length === 0) {
    throw invalid("messages must be a non-empty array.");
  }
  if (messages.length > LIMITS.maxMessages) {
    throw invalid(`At most ${LIMITS.maxMessages} messages per request.`);
  }

  let total = 0;
  const turns = messages.map((raw, index): ChatTurn => {
    if (typeof raw !== "object" || raw === null) {
      throw invalid(`messages[${index}] must be an object.`);
    }
    const { role, content } = raw as Record<string, unknown>;
    // "system" is rejected on purpose: only the server sets the system
    // prompt, so a modified client can't rewrite the assistant's rules.
    if (role !== "user" && role !== "assistant") {
      throw invalid(`messages[${index}].role must be 'user' or 'assistant'.`);
    }
    if (typeof content !== "string" || content.trim().length === 0) {
      throw invalid(`messages[${index}].content must be non-empty text.`);
    }
    if (content.length > LIMITS.maxMessageChars) {
      throw invalid(`messages[${index}] is too long.`);
    }
    total += content.length;
    return { role, content };
  });

  if (total > LIMITS.maxTotalChars) {
    throw invalid("Conversation is too long; start a new chat.");
  }
  if (turns[turns.length - 1].role !== "user") {
    throw invalid("The last message must come from the user.");
  }
  return { mode, messages: turns };
}

function invalid(message: string): InvalidRequestError {
  return new InvalidRequestError(message);
}
