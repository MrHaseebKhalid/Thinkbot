# ThinkBOT setup guide

> **Owner of the main project?** Everything below is already set up except a
> few account steps. Follow [docs/OWNER_STEPS.md](docs/OWNER_STEPS.md)
> instead; this guide is for forks and fresh copies.

This guide takes ThinkBOT from a fresh clone to a working app with real
accounts and AI replies. Steps marked **(free)** run on Firebase's Spark
plan. Only the Cloud Functions option needs the pay-as-you-go Blaze plan.

## 0. Old API keys (done)

Earlier versions committed Gemini and OpenRouter keys. All of them were
revoked on December 23, 2026, and the matching GitHub secret-scanning alerts
are closed (see [SECURITY.md](SECURITY.md#known-history)). Never paste a key
into Dart code again; the app is built so it never needs one.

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

Pick **one**. All three keep the Gemini key off the phone. The app and the
release workflow default to the **Cloudflare Worker**.

| Backend | Cost | Works for APKs from GitHub? | Choose with |
|---------|------|-----------------------------|-------------|
| Cloudflare Worker | Free | Yes | `AI_BACKEND=worker` (default) |
| Firebase AI Logic | Free | Only once the app is on Google Play (App Check) | `AI_BACKEND=ai_logic` |
| Cloud Function | Blaze plan (card) | Yes | `AI_BACKEND=functions` |

### Default: Cloudflare Worker (free)

`worker/` is a small gateway on Cloudflare's free Workers plan. It holds
the Gemini key as a Worker secret, accepts only signed-in users with a
verified email (it checks the Firebase ID token's signature itself), uses
the same request validation and server-side prompts as the Cloud Function,
and limits each user to 10 messages a minute and 100 a day.

The main project's Worker is already deployed at
`https://thinkbot-ai.mrhaseebkhalid.workers.dev` (the app's default
`AI_WORKER_URL`). It answers "not switched on yet" until it has a key:

1. Create a key in [Google AI Studio → API keys](https://aistudio.google.com/apikey).
   The free tier needs no card.
2. Store it on the Worker, never in the repo or the app. Either:
   - **Dashboard:** Cloudflare → *Workers & Pages* → `thinkbot-ai` →
     *Settings* → *Variables and Secrets* → *Add* → type **Secret**, name
     `GEMINI_API_KEY`, paste the key, *Deploy*; or
   - **CLI**, from `worker/`: `npx wrangler secret put GEMINI_API_KEY` and
     paste the key at the prompt.
3. Send a message in the app. That's it: no rebuild needed.

To deploy your own copy (a fork, or after changing the code):

```bash
cd worker
npm ci
npx wrangler login
npx wrangler deploy        # creates the Worker and its per-user counters
npx wrangler secret put GEMINI_API_KEY
```

Then build the app with `--dart-define=AI_WORKER_URL=https://<your-worker>.workers.dev`
(or set the repository variable of the same name for releases). Limits and
models are plain variables in `worker/wrangler.toml`; in a fork, also
change its `account_id` and `FIREBASE_PROJECT_ID`.

To redeploy automatically on every change, add a `CLOUDFLARE_API_TOKEN`
repository secret (Cloudflare's "Edit Cloudflare Workers" token template);
the **Deploy AI Worker** workflow then type-checks, tests and deploys
`worker/` whenever it changes on `main`.

> **Privacy note:** on Gemini's free tier, Google may use prompts and
> replies to improve its products. Tell users not to share sensitive
> information, or move to a paid Gemini tier before a wide launch.

### Option: Firebase AI Logic (free, needs Google Play)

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
   - **Unenforcing is only a stopgap.** Firebase made App Check mandatory
     for AI Logic: it can be set to *Unenforced* only until
     **January 21, 2027**, after which it is enforced for good. In practice
     the project's console may not even offer the switch. So the real
     requirement for AI replies in a release build is the Play Integrity
     setup above, which needs a Google Play developer account. Until then,
     use the Cloudflare Worker.
   - When App Check rejects a request, the app now says so ("could not be
     verified by Firebase App Check") instead of a generic error.

### Option: Cloud Function (Blaze plan, most control)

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
GitHub Release whenever you push a version tag, or when you start it from
**Actions → Release APK → Run workflow** with a tag such as `v1.0.1`.
The tag sets the app's version name (`v1.0.1` → `1.0.1`) and the run
number sets its version code, so each release installs as an update.

Add these under *Settings → Secrets and variables → Actions*:

| Name | Type | Purpose |
|------|------|---------|
| `GOOGLE_SERVICES_JSON` | secret | Full contents of `google-services.json` |
| `AI_BACKEND` | variable | `ai_logic` (default) or `functions` |
| `ANDROID_KEYSTORE_BASE64` | secret | The upload keystore, base64-encoded |
| `ANDROID_KEYSTORE_PASSWORD` | secret | Keystore password |
| `ANDROID_KEY_ALIAS` | secret | Key alias, e.g. `upload` |
| `ANDROID_KEY_PASSWORD` | secret | Key password |

**Without the four keystore secrets the APK is signed with a throwaway
debug key that changes every run**, so users have to uninstall before each
new version, and neither Google Play nor App Check can recognise it. The
run's summary prints the signing certificate's SHA-256 and warns when the
build is debug-signed.

### Adding the release key (one time, from the machine that has it)

With the [GitHub CLI](https://cli.github.com/) signed in, from the folder
that holds `upload-keystore.jks`:

```bash
# Linux / macOS
base64 -w0 upload-keystore.jks | gh secret set ANDROID_KEYSTORE_BASE64 -R MrHaseebKhalid/Thinkbot
# Windows PowerShell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | gh secret set ANDROID_KEYSTORE_BASE64 -R MrHaseebKhalid/Thinkbot

gh secret set ANDROID_KEYSTORE_PASSWORD -R MrHaseebKhalid/Thinkbot   # prompts; nothing is echoed
gh secret set ANDROID_KEY_ALIAS -R MrHaseebKhalid/Thinkbot
gh secret set ANDROID_KEY_PASSWORD -R MrHaseebKhalid/Thinkbot
```

Then print the key's fingerprints and add the SHA-256 (and SHA-1) to
**Firebase → Project settings → ThinkBOT Android → Add fingerprint**:

```bash
keytool -list -v -keystore upload-keystore.jks -alias upload
```

Keep a backup of the keystore and its passwords somewhere safe. Losing them
means the app can never be updated under the same identity.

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
