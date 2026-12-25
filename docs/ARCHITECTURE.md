# Architecture

ThinkBOT is split into layers that depend in one direction only:

```
features (screens + controllers)
        │ uses
        ▼
data/repositories (interfaces)  ◄── implemented by ──  data/local, data/firebase
        │
        ▼
data/models (plain Dart)
```

Screens never import Firebase or Hive. They talk to controllers, and
controllers talk to repository interfaces. Which implementation sits behind
an interface is decided once, at startup, in `lib/app/app_dependencies.dart`.

## Folders

| Path | Responsibility |
|------|----------------|
| `lib/app/` | Startup, dependency choice, root widget and auth gate |
| `lib/core/` | Theme, build config, validators, shared widgets, `AppFailure` |
| `lib/data/models/` | `AppUser`, `Conversation`, `ChatMessage` with JSON mapping |
| `lib/data/repositories/` | `AuthRepository`, `ChatRepository`, `AiRepository` contracts |
| `lib/data/local/` | Offline implementations on Hive, plus PBKDF2 password hashing |
| `lib/data/firebase/` | Firebase Auth, Firestore, Cloud Functions and AI Logic clients |
| `lib/data/ai/` | Prompts, history trimming and title cleanup shared by AI clients |
| `lib/features/*/` | One folder per feature: controller, screens, widgets |
| `functions/` | The `chat` Cloud Function (TypeScript) |
| `firestore.rules` | Server-side access control for chat data |

## Startup

1. `main()` shows `ThinkBotBootstrap`, which plays the boot splash.
2. In parallel, `AppDependencies.create()` initialises Hive, deletes the
   legacy plain-text data box, and tries to start Firebase.
3. Firebase starts → App Check is activated, then Firebase repositories
   plus the AI backend chosen by `--dart-define=AI_BACKEND` (`ai_logic` by
   default, `functions` for the Cloud Function). Otherwise → local
   repositories and an AI placeholder that explains what to configure.
4. `ThinkBotApp` provides `AuthController` and a `ChatController` that
   re-attaches whenever the signed-in user changes.
5. `AuthGate` shows the opener, the email verification screen or the chat.

## State

- `AuthController` wraps `AuthRepository`: current user, readiness, a busy
  flag and every account action. Failures are thrown as `AppFailure` for the
  screen to show.
- `ChatController` owns the conversation list (a live stream), the open
  conversation's messages, the in-flight request and the word-by-word reveal.
  A generation counter discards replies that arrive after the user switched
  chats, and a conversation is only created when its first message is sent.

## Chat data (Firestore)

```
users/{uid}/conversations/{conversationId}
    title, createdAt, updatedAt            (epoch millis)
users/{uid}/conversations/{conversationId}/messages/{messageId}
    role ("user" | "assistant"), content, createdAt
usage/{uid}/days/{yyyy-mm-dd}              (Cloud Function only)
    count, updatedAt
```

Rules allow each user to read and write only under their own `uid`, check
the shape of every document, keep messages append-only and close `usage` to
clients entirely.

## AI request path

Default (free):

```
App ──(Firebase ID token)──► thinkbot-ai Worker ──(key from Worker secret)──► Gemini
                                  │ verifies token + verified email, validates input,
                                  │ adds system prompt, per-user minute/day limits
                                  │ (Durable Object), falls back across models
```

Same design on the Blaze plan:

```
App ──(Firebase ID token)──► chat Cloud Function ──(key from Secret Manager)──► Gemini
```

Once the app ships on Google Play (App Check with Play Integrity):

```
App ──(App Check token)──► Firebase AI Logic proxy (Firebase holds the key) ──► Gemini
```

`worker/` imports its validation, prompts and Gemini client from
`functions/src`, so both servers enforce the same rules.

The app trims history to the newest 40 turns / 48k characters before
sending, matching the function's limits.

## Testing

| Suite | Command |
|-------|---------|
| Dart unit and widget tests | `flutter test` |
| Function unit tests | `cd functions && npm test` |
| Firestore rules | `cd functions && npm run test:rules` |

CI runs all three on every push; the release workflow re-runs the Flutter
tests before building an APK.
