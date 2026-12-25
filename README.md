# ThinkBOT

> An AI chat assistant for Android, built with Flutter and Firebase, where the
> AI key never ships inside the app.

[![CI](https://github.com/MrHaseebKhalid/Thinkbot/actions/workflows/ci.yml/badge.svg)](https://github.com/MrHaseebKhalid/Thinkbot/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.35-02569B?style=flat-square&logo=flutter&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20·%20Firestore%20·%20Functions-FFCA28?style=flat-square&logo=firebase&logoColor=black)
![Gemini](https://img.shields.io/badge/Gemini-2.5-4285F4?style=flat-square&logo=google&logoColor=white)

<p align="center">
  <img src="docs/screenshots/opener.png" width="180" alt="Opener screen">
  <img src="docs/screenshots/chat_empty.png" width="180" alt="New chat with suggestions">
  <img src="docs/screenshots/chat_conversation.png" width="180" alt="Markdown answer">
  <img src="docs/screenshots/drawer.png" width="180" alt="Chat history drawer">
  <img src="docs/screenshots/profile.png" width="180" alt="Profile and account settings">
</p>

## What it does

- **Chat with Gemini** and get clear, Markdown-formatted answers: headings,
  lists, tables and code blocks, revealed word by word.
- **Accounts that are actually secure:** sign up, email verification,
  password reset by email, password change and account deletion, all on
  Firebase Authentication.
- **Your chats, synced:** every conversation is saved per user in Firestore,
  named automatically from its first message, and can be renamed or deleted
  from the history drawer.
- **Works before it's wired up:** without Firebase the app runs in offline
  mode with on-device accounts (PBKDF2-hashed passwords) and local chats.

## Security first

The first version of ThinkBOT shipped a Gemini key inside the app. It is
gone, and the app is now built so it never needs one:

- AI calls go through a small **Cloudflare Worker** on the free plan by
  default. It holds the key as a secret, verifies the user's Firebase
  sign-in itself, validates every request, keeps the system prompt on the
  server and limits each user per minute and per day. The same design runs
  as a **Cloud Function** (Blaze plan), and **Firebase AI Logic** with App
  Check is ready for when the app ships on Google Play.
- **Firestore rules** keep each user's chats private, check every document's
  shape and make messages append-only. They are tested in CI against the
  emulator.

See [SECURITY.md](SECURITY.md) for details.

## Tech stack

| Layer | Choice |
|-------|--------|
| App | Flutter 3.35, Dart 3.9, Material 3 dark theme |
| State | `provider` with one `ChangeNotifier` per feature |
| Auth & data | Firebase Authentication, Cloud Firestore (offline cache) |
| AI | Gemini 2.5 Flash via a Cloudflare Worker (TypeScript, free plan), a Cloud Function or Firebase AI Logic |
| Offline mode | Hive with PBKDF2-HMAC-SHA256 password hashing |
| Rendering | `gpt_markdown` |
| Quality | 51 Dart unit/widget tests, 22 function and rules tests, GitHub Actions CI |
| Delivery | Release APK built and published by GitHub Actions |

## Project structure

```
lib/
  app/        Startup, dependency choice, root widget, auth gate
  core/       Theme, config, validators, shared widgets, errors
  data/       Models, repository contracts, local and Firebase implementations
  features/   onboarding · auth · chat · profile (controllers, screens, widgets)
functions/    The chat Cloud Function, shared validation/prompts, and the rules tests
worker/       The free AI gateway on Cloudflare Workers and its tests
docs/         Build plan, architecture notes, screenshots
```

More in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and the phased
[build plan](docs/PLAN.md).

## Getting started

```bash
git clone https://github.com/MrHaseebKhalid/Thinkbot.git
cd Thinkbot
flutter pub get
flutter run          # starts in offline mode
flutter test
```

If you own this repository, the few remaining account steps are listed in
[docs/OWNER_STEPS.md](docs/OWNER_STEPS.md).

To connect Firebase and turn on AI replies in a fork, follow [SETUP.md](SETUP.md). It
covers the free setup (Auth, Firestore, the AI Worker), the optional Blaze
setup for the Cloud Function, release signing and Play Store steps.

## Download

Release APKs are attached to each
[GitHub Release](https://github.com/MrHaseebKhalid/Thinkbot/releases).

## Author

Built by [**Haseeb Khalid**](https://github.com/MrHaseebKhalid) ·
[mrhaseebkhalid.com](https://mrhaseebkhalid.com)

Designed and directed by Haseeb, with code written in collaboration with
[Claude](https://claude.com/claude-code) by Anthropic.
