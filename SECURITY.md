# Security

## Reporting a problem

Please report vulnerabilities privately through
[GitHub security advisories](https://github.com/MrHaseebKhalid/Thinkbot/security/advisories/new)
rather than a public issue.

## How ThinkBOT protects users and the project

- **No secrets in the app.** The Gemini key lives in Google Secret Manager
  (Cloud Function path) or is held by Firebase (AI Logic path). Firebase
  client config is not a secret, but it is still kept out of this public
  repo.
- **Authenticated AI access.** The `chat` function rejects callers without a
  Firebase ID token and limits each user to a daily number of requests.
- **Server-owned prompts.** The function ignores client-supplied system
  prompts and caps message counts and sizes.
- **Owner-only data.** Firestore rules restrict every conversation and
  message to its owner, validate document shapes and keep messages
  append-only. The rules are tested against the emulator in CI.
- **Passwords.** Firebase Auth handles online accounts. Offline accounts
  are hashed with salted PBKDF2-HMAC-SHA256 and compared in constant time.
- **Re-authentication.** Changing the password or deleting the account
  requires the current password.

## Known history

Versions before the security fix (pull request #1) committed live API keys.
They have been removed from the code, and the owner has been asked to
revoke them; treat any key found in old commits as compromised.
