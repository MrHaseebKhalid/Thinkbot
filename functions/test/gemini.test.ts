import { describe, expect, it, vi } from "vitest";

import { FetchLike, GeminiUnavailableError, extractText, generateText } from "../src/gemini.js";

const ok = (text: string) => ({
  status: 200,
  text: async () => JSON.stringify({ candidates: [{ content: { parts: [{ text }] } }] }),
});
const status = (code: number) => ({ status: code, text: async () => "{}" });

const base = {
  apiKey: "test-key",
  models: ["primary", "fallback"],
  systemPrompt: "Be helpful",
  messages: [{ role: "user" as const, content: "Hi" }],
  temperature: 0.5,
  maxOutputTokens: 100,
};

describe("generateText", () => {
  it("sends the key in a header, never in the URL", async () => {
    const fetchImpl = vi.fn<FetchLike>(async () => ok("Hello"));
    await generateText({ ...base, fetchImpl });

    const [url, init] = fetchImpl.mock.calls[0];
    expect(url).not.toContain("test-key");
    expect(init.headers["x-goog-api-key"]).toBe("test-key");
    const body = JSON.parse(init.body);
    expect(body.systemInstruction.parts[0].text).toBe("Be helpful");
    expect(body.contents[0]).toEqual({ role: "user", parts: [{ text: "Hi" }] });
  });

  it("falls back to the next model on quota errors", async () => {
    const fetchImpl = vi
      .fn<FetchLike>()
      .mockResolvedValueOnce(status(429))
      .mockResolvedValueOnce(ok("From fallback"));
    await expect(generateText({ ...base, fetchImpl })).resolves.toBe("From fallback");
    expect(fetchImpl.mock.calls[1][0]).toContain("/fallback:generateContent");
  });

  it("reports unavailability when every model fails", async () => {
    const fetchImpl = vi.fn<FetchLike>(async () => status(503));
    await expect(generateText({ ...base, fetchImpl })).rejects.toBeInstanceOf(
      GeminiUnavailableError,
    );
  });

  it("fails fast on a request error such as a bad key", async () => {
    const fetchImpl = vi.fn<FetchLike>(async () => status(400));
    await expect(generateText({ ...base, fetchImpl })).rejects.toThrow(/HTTP 400/);
    expect(fetchImpl).toHaveBeenCalledTimes(1);
  });

  it("maps assistant turns to Gemini's model role", async () => {
    const fetchImpl = vi.fn<FetchLike>(async () => ok("ok"));
    await generateText({
      ...base,
      messages: [
        { role: "user", content: "a" },
        { role: "assistant", content: "b" },
        { role: "user", content: "c" },
      ],
      fetchImpl,
    });
    const roles = JSON.parse(fetchImpl.mock.calls[0][1].body).contents.map(
      (c: { role: string }) => c.role,
    );
    expect(roles).toEqual(["user", "model", "user"]);
  });
});

describe("extractText", () => {
  it("joins parts and trims", () => {
    expect(
      extractText({ candidates: [{ content: { parts: [{ text: " Hello " }, { text: "world" }] } }] }),
    ).toBe("Hello world");
  });

  it("returns null for blocked or empty answers", () => {
    expect(extractText({ candidates: [{ finishReason: "SAFETY" }] })).toBeNull();
    expect(extractText({ candidates: [] })).toBeNull();
    expect(extractText({})).toBeNull();
  });
});
