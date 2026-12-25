# Security

## Reporting a problem

Please report vulnerabilities privately through
[GitHub security advisories](https://github.com/MrHaseebKhalid/Thinkbot/security/advisories/new)
rather than a public issue.

## How ThinkBOT protects users and the project

- **No secrets in the app.** The Gemini key is a Cloudflare Worker secret
  (default path), lives in Google Secret Manager (Cloud Function path) or
  is held by Firebase (AI Logic path). Firebase client config is not a
  secret, but it is still kept out of this public repo.
- **Authenticated AI access.** The Worker verifies the Firebase ID token's
  RS256 signature against Google's published keys (pinned algorithm,
  audience, issuer, expiry) and requires a verified email; the `chat`
  function relies on the Firebase SDK for the same check. Both limit each
  user (the Worker per minute and per day, in a per-user Durable Object).
- **Server-owned prompts.** Both servers ignore client-supplied system
  prompts and cap message counts and sizes, using the same validation code.
- **No content in logs.** Server logs record failures with the user ID and
  error, never the user's messages.
- **Owner-only data.** Firestore rules restrict every conversation and
  message to its owner, validate document shapes and keep messages
  append-only. The rules are tested against the emulator in CI.
- **Passwords.** Firebase Auth handles online accounts. Offline accounts
  are hashed with salted PBKDF2-HMAC-SHA256 and compared in constant time.
- **Re-authentication.** Changing the password or deleting the account
  requires the current password.

## Known history

Versions before the security fix (pull request #1) committed two Gemini
API keys and one OpenRouter key. They were removed from the code in #1 and
**revoked by the owner on December 23, 2026**; GitHub's secret-scanning
alerts for them are closed as revoked. The keys still appear in old commits
but no longer work. The history was deliberately not rewritten: revoking is
what makes a leaked key safe, and rewriting would break existing clones and
pull request links without removing copies already made.
