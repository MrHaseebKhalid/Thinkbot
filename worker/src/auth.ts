/**
 * Verifies Firebase Authentication ID tokens without the Admin SDK, using
 * only Web Crypto, so it runs on Cloudflare Workers.
 *
 * The checks follow Firebase's documented rules for third-party verification:
 * RS256 signature by one of Google's securetoken keys, `aud` equal to the
 * project ID, `iss` equal to https://securetoken.google.com/<project>, a
 * non-empty `sub`, and `exp` / `iat` / `auth_time` consistent with now.
 */

/** Google's public keys for Firebase ID tokens, in JWK form. */
export const GOOGLE_JWKS_URL =
  "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";

/** Small clock-skew allowance for tokens minted a moment "in the future". */
const CLOCK_SKEW_SECONDS = 60;
/** Never refetch keys for an unknown `kid` more often than this. */
const MIN_REFRESH_MS = 60_000;

export interface FirebaseClaims {
  sub: string;
  aud: string;
  iss: string;
  exp: number;
  iat: number;
  auth_time?: number;
  email?: string;
  email_verified?: boolean;
}

export type SigningJwk = JsonWebKey & { kid: string };

/** Fetches Google's keys and how long they may be cached. */
export type KeyFetcher = () => Promise<{ keys: SigningJwk[]; maxAgeSeconds: number }>;

/** A token that must be rejected; the message is safe to return. */
export class AuthError extends Error {
  constructor(message: string) {
    super(message);
    this.name = "AuthError";
  }
}

export const fetchGoogleKeys: KeyFetcher = async () => {
  const response = await fetch(GOOGLE_JWKS_URL);
  if (!response.ok) {
    throw new Error(`Could not load Firebase signing keys (HTTP ${response.status}).`);
  }
  const maxAge = /max-age=(\d+)/.exec(response.headers.get("cache-control") ?? "")?.[1];
  const body = (await response.json()) as { keys?: SigningJwk[] };
  return { keys: body.keys ?? [], maxAgeSeconds: maxAge ? Number(maxAge) : 3600 };
};

interface KeyCache {
  keys: Map<string, CryptoKey>;
  expiresAt: number;
  fetchedAt: number;
}

// Module scope survives between requests on the same isolate, so keys are
// fetched about once per hour instead of on every chat message.
let cache: KeyCache | null = null;

/** Clears the key cache; for tests. */
export function resetKeyCache(): void {
  cache = null;
}

async function signingKey(kid: string, fetchKeys: KeyFetcher, nowMs: number): Promise<CryptoKey> {
  const stale = !cache || cache.expiresAt <= nowMs;
  const unknownKid = !!cache && !cache.keys.has(kid) && nowMs - cache.fetchedAt >= MIN_REFRESH_MS;
  if (stale || unknownKid) {
    const { keys, maxAgeSeconds } = await fetchKeys();
    const imported = new Map<string, CryptoKey>();
    for (const jwk of keys) {
      imported.set(
        jwk.kid,
        await crypto.subtle.importKey(
          "jwk",
          jwk,
          { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
          false,
          ["verify"],
        ),
      );
    }
    cache = { keys: imported, expiresAt: nowMs + maxAgeSeconds * 1000, fetchedAt: nowMs };
  }
  const key = cache?.keys.get(kid);
  if (!key) throw new AuthError("Unknown signing key.");
  return key;
}

function base64UrlToBytes(input: string): Uint8Array {
  const base64 = input.replace(/-/g, "+").replace(/_/g, "/");
  const padded = base64 + "=".repeat((4 - (base64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
  return bytes;
}

function decodeJson(segment: string): Record<string, unknown> {
  try {
    return JSON.parse(new TextDecoder().decode(base64UrlToBytes(segment)));
  } catch {
    throw new AuthError("Malformed token.");
  }
}

export interface VerifyOptions {
  projectId: string;
  fetchKeys?: KeyFetcher;
  /** Current time in milliseconds; injectable for tests. */
  nowMs?: number;
}

/** Returns the token's claims, or throws [AuthError]. */
export async function verifyFirebaseIdToken(
  token: string,
  options: VerifyOptions,
): Promise<FirebaseClaims> {
  const parts = token.split(".");
  if (parts.length !== 3) throw new AuthError("Malformed token.");
  const [headerPart, payloadPart, signaturePart] = parts;

  const header = decodeJson(headerPart);
  // Pin the algorithm: accepting whatever the header says is the classic
  // "alg: none" / HMAC-confusion hole.
  if (header.alg !== "RS256" || typeof header.kid !== "string") {
    throw new AuthError("Unsupported token type.");
  }

  const nowMs = options.nowMs ?? Date.now();
  const key = await signingKey(header.kid, options.fetchKeys ?? fetchGoogleKeys, nowMs);
  const valid = await crypto.subtle.verify(
    "RSASSA-PKCS1-v1_5",
    key,
    base64UrlToBytes(signaturePart),
    new TextEncoder().encode(`${headerPart}.${payloadPart}`),
  );
  if (!valid) throw new AuthError("Invalid token signature.");

  const claims = decodeJson(payloadPart) as unknown as FirebaseClaims;
  const now = Math.floor(nowMs / 1000);
  if (claims.aud !== options.projectId) throw new AuthError("Token is for another project.");
  if (claims.iss !== `https://securetoken.google.com/${options.projectId}`) {
    throw new AuthError("Token has the wrong issuer.");
  }
  if (typeof claims.sub !== "string" || claims.sub.length === 0 || claims.sub.length > 128) {
    throw new AuthError("Token has no user.");
  }
  if (typeof claims.exp !== "number" || claims.exp <= now) throw new AuthError("Token expired.");
  if (typeof claims.iat !== "number" || claims.iat > now + CLOCK_SKEW_SECONDS) {
    throw new AuthError("Token issued in the future.");
  }
  if (claims.auth_time !== undefined && claims.auth_time > now + CLOCK_SKEW_SECONDS) {
    throw new AuthError("Token sign-in time is in the future.");
  }
  return claims;
}
