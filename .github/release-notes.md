## Install

1. Download the APK below on an Android phone (Android 7.0 or newer).
2. Open it and allow installing from this source when asked.

## What's inside

- Sign up, sign in, email verification and password reset
- Chats saved per account, with history, rename and delete
- Answers rendered as Markdown with copy actions
- AI requests go through a secure backend; no API key ships in the app

AI replies go through Firebase AI Logic, which only answers builds that
Firebase App Check can verify. If the app says a build "could not be
verified", AI replies are off for that build; sign-in and saved chats
still work.

If the app shows "Offline mode", this build was made without Firebase
config: accounts and chats stay on the phone and AI replies are off.
See SETUP.md in the repository to connect Firebase.
