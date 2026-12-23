# ThinkBOT — Build Plan

This plan takes ThinkBOT from a prototype to a complete, secure, release-ready
Android app. Each phase lands as its own branch and pull request, so `main`
always builds and every phase can be reviewed on its own.

## Where it started

- One `DataProvider` held every piece of state: auth, chats, UI flags, the
  system prompt and the AI client.
- Sign-up and sign-in were simulated on the device. Passwords were stored in
  plain text in Hive, and the OTP screens never sent a code.
- The Gemini API key was hard-coded in the app and pushed to a public repo.
- The Android manifest had no `INTERNET` permission, so a release build could
  not reach the network.

## Target architecture

```
lib/
  app/            App widget, routing, dependency wiring
  core/           Config, theme, validators, shared widgets, errors
  data/
    models/       AppUser, Conversation, ChatMessage (plain Dart, JSON)
    repositories/ Abstract contracts the UI depends on
    local/        Hive implementations (offline / demo mode, tests)
    firebase/     Firebase Auth, Firestore, Cloud Functions, AI Logic
  features/
    onboarding/   Splash and opener
    auth/         Sign in, sign up, reset password, verify email
    chat/         Chat screen, history drawer, message rendering
    profile/      Profile and settings
functions/        Firebase Cloud Function that talks to Gemini
```

- **State:** `provider` with one small `ChangeNotifier` per feature.
- **Backends behind interfaces:** the UI only sees `AuthRepository`,
  `ChatRepository` and `AiRepository`. The app picks Firebase when it is
  configured and falls back to local storage when it is not, so it always runs.
- **AI calls never carry a key.** They go through either a Cloud Function that
  reads the key from Secret Manager, or Firebase AI Logic, where Firebase holds
  the key. Both require a signed-in Firebase user.

## Phases

| # | Phase | Outcome |
|---|-------|---------|
| 0 | Security | Leaked key removed from code, secret files ignored |
| 1 | Foundation | Plan, app id, permissions, dependencies, theme and config |
| 2 | Data layer | Models, repository contracts, local implementations, unit tests |
| 3 | Backend | Cloud Function, Firestore rules, Firebase repositories |
| 4 | Features | Controllers and every screen rebuilt on the new layers |
| 5 | Quality | Widget tests, CI, signed-ready APK built on GitHub Actions |
| 6 | Docs | README, setup guide and architecture notes |

## Definition of done

Development is complete and working; only publishing (Play Console listing,
upload key, store assets) is left.
