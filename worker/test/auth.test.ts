import { beforeAll, beforeEach, describe, expect, it } from "vitest";

import { AuthError, type KeyFetcher, resetKeyCache, verifyFirebaseIdToken } from "../src/auth.js";

const PROJECT = "thinkbot-test";
const NOW_MS = Date.UTC(2026, 11, 25, 12, 0, 0);
const NOW = Math.floor(NOW_MS / 1000);

let signingKey: CryptoKey;
let otherKey: CryptoKey;
let fetchKeys: KeyFetcher;
let fetchCount = 0;

/** base64url without Node's Buffer, so the test type-checks against Workers types. */
function toBase64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

const encode = (value: unknown) =>
  toBase64Url(new TextEncoder().encode(typeof value === "string" ? value : JSON.stringify(value)));

async function sign(
  payload: Record<string, unknown>,
  { key = signingKey, header = { alg: "RS256", kid: "key-1", typ: "JWT" } } = {},
): Promise<string> {
  const unsigned = `${encode(header)}.${encode(payload)}`;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsigned),
  );
  return `${unsigned}.${toBase64Url(new Uint8Array(signature))}`;
}

const validClaims = (overrides: Record<string, unknown> = {}) => ({
  aud: PROJECT,
  iss: `https://securetoken.google.com/${PROJECT}`,
  sub: "user-123",
  iat: NOW - 60,
  auth_time: NOW - 120,
  exp: NOW + 3000,
  email: "a@example.com",
  email_verified: true,
  ...overrides,
});

const verify = (token: string) =>
  verifyFirebaseIdToken(token, { projectId: PROJECT, fetchKeys, nowMs: NOW_MS });

beforeAll(async () => {
  const algorithm = {
    name: "RSASSA-PKCS1-v1_5",
    modulusLength: 2048,
    publicExponent: new Uint8Array([1, 0, 1]),
    hash: "SHA-256",
  } as const;
  // Workers' types return a union here; RSA always yields a key pair.
  const pair = (await crypto.subtle.generateKey(algorithm, true, ["sign", "verify"])) as CryptoKeyPair;
  const other = (await crypto.subtle.generateKey(algorithm, true, ["sign", "verify"])) as CryptoKeyPair;
  signingKey = pair.privateKey;
  otherKey = other.privateKey;
  const publicJwk = (await crypto.subtle.exportKey("jwk", pair.publicKey)) as JsonWebKey;
  fetchKeys = async () => {
    fetchCount++;
    return { keys: [{ ...publicJwk, kid: "key-1" }], maxAgeSeconds: 3600 };
  };
});

beforeEach(() => {
  resetKeyCache();
  fetchCount = 0;
});

describe("verifyFirebaseIdToken", () => {
  it("accepts a valid token and returns its claims", async () => {
    const claims = await verify(await sign(validClaims()));
    expect(claims.sub).toBe("user-123");
    expect(claims.email_verified).toBe(true);
  });

  it("caches Google's keys between requests", async () => {
    await verify(await sign(validClaims()));
    await verify(await sign(validClaims()));
    expect(fetchCount).toBe(1);
  });

  it.each([
    ["another project", { aud: "someone-else" }],
    ["the wrong issuer", { iss: "https://evil.example.com/thinkbot-test" }],
    ["no user", { sub: "" }],
    ["an expired token", { exp: NOW - 1 }],
    ["a token from the future", { iat: NOW + 3600 }],
    ["a sign-in time in the future", { auth_time: NOW + 3600 }],
  ])("rejects %s", async (_label, overrides) => {
    await expect(verify(await sign(validClaims(overrides)))).rejects.toBeInstanceOf(AuthError);
  });

  it("rejects a token signed by a different key", async () => {
    const forged = await sign(validClaims(), { key: otherKey });
    await expect(verify(forged)).rejects.toThrow(/signature/);
  });

  it("rejects a tampered payload", async () => {
    const [header, , signature] = (await sign(validClaims())).split(".");
    const tampered = `${header}.${encode(validClaims({ sub: "admin" }))}.${signature}`;
    await expect(verify(tampered)).rejects.toThrow(/signature/);
  });

  it("pins RS256 and refuses other algorithms", async () => {
    const token = await sign(validClaims(), { header: { alg: "none", kid: "key-1", typ: "JWT" } });
    await expect(verify(token)).rejects.toThrow(/Unsupported/);
  });

  it("rejects an unknown key id", async () => {
    const token = await sign(validClaims(), { header: { alg: "RS256", kid: "nope", typ: "JWT" } });
    await expect(verify(token)).rejects.toThrow(/Unknown signing key/);
  });

  it("rejects garbage", async () => {
    await expect(verify("not-a-token")).rejects.toBeInstanceOf(AuthError);
    await expect(verify("a.b.c")).rejects.toBeInstanceOf(AuthError);
  });
});
