# ThinkBOT setup guide

This guide takes ThinkBOT from a fresh clone to a working app with real
accounts and AI replies. Steps marked **(free)** run on Firebase's Spark
plan. Only the Cloud Functions option needs the pay-as-you-go Blaze plan.

## 0. Revoke the old API keys first

Earlier versions of this repository contained Gemini and OpenRouter API
keys in the source and in the git history. Removing them from the code does
**not** make them safe: anyone can still read old commits.

1. Open [Google AI Studio → API keys](https://aistudio.google.com/apikey)
   and delete every key that was ever pasted into this project. If a key
   isn't listed there, open the [Google Cloud credentials page](https://console.cloud.google.com/apis/credentials)
   for each of your projects and delete it there.
2. Sign in to [OpenRouter → Keys](https://openrouter.ai/settings/keys) and
   delete the old key.
3. Never paste a key into Dart code again. The app is built so it never
   needs one.

## 1. Run it locally (offline mode)

```bash
flutter pub get
flutter run
```

Without Firebase the app starts in **offline mode**: accounts and chats are
stored on the phone (passwords hashed with PBKDF2), and a banner explains
that AI replies are off. This is useful for UI work and demos.

> **Windows tip:** if Gradle fails with PKIX/SSL errors, point it at Android
> Studio's JDK in your *user* Gradle file,
> `%USERPROFILE%\.gradle\gradle.properties`:
>
> ```properties
> org.gradle.java.home=C:\\Program Files\\Android\\Android Studio\\jbr
> ```
>
> Don't put this in the repo's `android/gradle.properties`; it breaks every
> other machine and CI.

## 2. Create the Firebase project (free)

> **Already done for the main project.** `thinkbot-eecf7` exists on the
> Spark plan with Email/Password sign-in, a Firestore database in
> `asia-south1` (Mumbai), the rules from `firestore.rules` published, and the
> Android app `com.mrhaseebkhalid.thinkbot` registered. `.firebaserc`
> points the Firebase CLI at it. What's left is downloading
> `google-services.json` from **Project settings → Your apps** (step 5).
> Follow the steps below only for a fork or a fresh copy.

1. Go to the [Firebase console](https://console.firebase.google.com) and
   create a project, for example `thinkbot`. Analytics is optional.
2. **Authentication → Sign-in method →** enable **Email/Password**.
3. **Authentication → Templates:** optionally set the sender name and
   customise the verification and password-reset emails.
4. **Firestore Database → Create database →** production mode, in the
   region closest to your users.
5. **Project settings → Your apps → Add app → Android**, package name
   `com.mrhaseebkhalid.thinkbot`. Download `google-services.json` into
   `android/app/`. It is git-ignored on purpose.

Deploy the security rules (works on the free plan):

```bash
npm install -g firebase-tools
firebase login
firebase use --add            # forks only: .firebaserc already selects thinkbot-eecf7
firebase deploy --only firestore
```

Run the app again: it now uses Firebase Auth and Firestore. Sign-up sends a
verification email, and the app continues as soon as the link is opened.

## 3. Connect the AI

Pick **one**. Both keep the Gemini key off the phone. The app and the
release workflow default to **Option A**.

### Option A: Firebase AI Logic (free, the default)

1. In the console open **AI Logic → Get started → Gemini Developer API →
   Enable API**. This step accepts the Gemini API Additional Terms of
   Service, so the project owner does it. Firebase creates and stores the
   Gemini key for you.
2. Run the app. No flag is needed, because `ai_logic` is the default:

   ```bash
   flutter run
   ```

3. **App Check.** Enabling AI Logic also *enforces* App Check for it, and
   the app activates App Check at startup (`lib/app/app_dependencies.dart`):

   - **Debug builds** use the debug provider. The first run prints a debug
     token in the log; add it under **App Check → Apps → ThinkBOT Android →
     Manage debug tokens**, or AI replies are refused.
   - **Release builds** use Play Integrity. It needs a stable release
     signing key (step 4), that key's SHA-256 registered under **App Check →
     Apps**, and the Firebase project linked in **Play Console → App
     integrity**. For APKs installed outside Google Play, relax the verdict
     to *device integrity* only, since sideloaded installs can't be
     "Play recognized".
   - **Until all of that is in place**, set **App Check → APIs → Firebase AI
     Logic** to *Unenforced* (monitoring only), or GitHub-built APKs get no
     AI replies. On the Spark plan the worst case while unenforced is that
     someone burns the free daily quota; nothing can be charged. Switch
     enforcement back on once the app ships on Google Play.

### Option B: Cloud Function (Blaze plan, most control)

The `chat` function in `functions/` checks the user's sign-in, validates
every request, applies a per-user daily limit (150 by default) and keeps
the system prompt on the server.

1. **Upgrade to Blaze:** console → ⚙ → *Usage and billing* → *Modify plan*
   → **Blaze**, and add a card. Blaze includes the same free monthly
   allowance as Spark; you pay only above it.
2. **Set a budget alert** right away: Google Cloud console → *Billing* →
   *Budgets & alerts* → create a budget of, say, $5 with email alerts at
   50%, 90% and 100%.
3. Create a **new** key in [Google AI Studio](https://aistudio.google.com/apikey)
   and store it as a secret (you'll be prompted to paste it; it never
   touches the repo):

   ```bash
   firebase functions:secrets:set GEMINI_API_KEY
   ```

4. Deploy:

   ```bash
   cd functions && npm ci && cd ..
   firebase deploy --only functions
   ```

5. Build with the function backend
   (`flutter run --dart-define=AI_BACKEND=functions`, or set the repository
   variable `AI_BACKEND=functions` for releases). Optional tuning in
   `functions/.env`:

   ```properties
   GEMINI_MODELS=gemini-2.5-flash,gemini-2.5-flash-lite
   DAILY_MESSAGE_LIMIT=150
   ```

Test locally without deploying:

```bash
cd functions
npm test              # unit tests
npm run test:rules    # Firestore rules against the emulator (needs Java 25+)
```

## 4. Release APKs from GitHub

`.github/workflows/release.yml` builds a release APK and attaches it to a
GitHub Release whenever you push a version tag:

```bash
git tag v1.0.0 && git push origin v1.0.0
```

It can also be started by hand from the **Actions** tab. Add these under
*Settings → Secrets and variables → Actions* to make the build real:

| Name | Type | Purpose |
|------|------|---------|
| `GOOGLE_SERVICES_JSON` | secret | Full contents of `google-services.json` |
| `AI_BACKEND` | variable | `functions` (default) or `ai_logic` |
| `ANDROID_KEYSTORE_BASE64` | secret | `base64 -w0 upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | secret | Keystore password |
| `ANDROID_KEY_ALIAS` | secret | Key alias, e.g. `upload` |
| `ANDROID_KEY_PASSWORD` | secret | Key password |

Without the keystore secrets the APK is signed with a debug key: fine for
testing, not accepted by the Play Store.

## 5. Publishing to Google Play

1. Create an upload key once and keep it safe (losing it means you can't
   update the app):

   ```bash
   keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA \
     -keysize 2048 -validity 10000 -alias upload
   ```

2. For local release builds, put it in `android/app/` and create
   `android/key.properties` (both git-ignored):

   ```properties
   storeFile=upload-keystore.jks
   storePassword=...
   keyAlias=upload
   keyPassword=...
   ```

3. Build an app bundle: `flutter build appbundle --release`.
4. In Play Console, create the app, complete the store listing, content
   rating and data-safety form (the app stores email, name and chat
   messages in Firebase), then upload the bundle to internal testing.
5. Add the SHA-1 and SHA-256 of the Play app-signing key to the Android
   app in Firebase project settings, and to App Check if you enabled it.
