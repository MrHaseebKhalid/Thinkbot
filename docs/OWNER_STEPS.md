# Owner steps

Everything that can be automated is done. These steps need the owner's own
accounts or secrets, so they stay manual. Do them in order; each takes a
few minutes. Nothing here costs money.

| # | Step | Where | Time |
|---|------|-------|------|
| 1 | Give the AI server a Gemini key | Google AI Studio, then Cloudflare | 2 min |
| 2 | Load the release signing key | Laptop terminal | 3 min |
| 3 | Release v1.0.1 | GitHub Actions | 1 min + build |
| 4 | Test on a phone | Android phone | 5 min |
| 5 | (Optional) Auto-deploy the AI server | Cloudflare, then GitHub | 3 min |

## 1. Give the AI server a Gemini key

The AI server (`thinkbot-ai` on Cloudflare) is live but answers
"AI replies aren't switched on" until it has a key. The key never goes into
the app or this repository.

1. Open [Google AI Studio → API keys](https://aistudio.google.com/apikey)
   and click **Create API key**. Copy it. The free tier needs no card.
2. Open the [Cloudflare dashboard](https://dash.cloudflare.com) →
   **Workers & Pages** → **thinkbot-ai** → **Settings** →
   **Variables and Secrets** → **Add**.
3. Type: **Secret**. Name: `GEMINI_API_KEY`. Value: paste the key.
   Click **Deploy**.

That's all; the app needs no rebuild. To check, open
`https://thinkbot-ai.mrhaseebkhalid.workers.dev/` in a browser: it should
say `{"service":"thinkbot-ai","ok":true}`.

## 2. Load the release signing key

Without it, every release is signed with a throwaway key, so a new version
can't install over the old one and Google Play can't accept it. From the
laptop folder that holds `upload-keystore.jks`, in PowerShell, with the
[GitHub CLI](https://cli.github.com/) signed in (`gh auth login`):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | gh secret set ANDROID_KEYSTORE_BASE64 -R MrHaseebKhalid/Thinkbot
gh secret set ANDROID_KEYSTORE_PASSWORD -R MrHaseebKhalid/Thinkbot
gh secret set ANDROID_KEY_ALIAS -R MrHaseebKhalid/Thinkbot
gh secret set ANDROID_KEY_PASSWORD -R MrHaseebKhalid/Thinkbot
```

The last three prompt for the value, and nothing is shown while you type.
If you don't remember the alias, this lists it (it asks for the keystore
password):

```powershell
keytool -list -keystore upload-keystore.jks
```

Keep a backup of the keystore file and both passwords somewhere safe.
Losing them means the app can never be updated under the same identity.

## 3. Release v1.0.1

**Actions** → **Release APK** → **Run workflow** → tag `v1.0.1` → **Run**.
When it finishes, the run summary shows the signing certificate's SHA-256
and no "debug-signed" warning, and the APK is on the
[Releases](https://github.com/MrHaseebKhalid/Thinkbot/releases) page.

## 4. Test on a phone

1. Uninstall ThinkBOT v1.0.0 first: it was signed with a throwaway key, so
   Android won't update it in place.
2. Download `ThinkBOT-v1.0.1.apk` from the release on the phone and
   install it.
3. Sign up, open the verification email, then send a message.

What the app may say, and what it means:

| Message | Meaning |
|---------|---------|
| A normal reply | Everything works. |
| "Please verify your email address…" | Open the verification link first. |
| "AI replies are not switched on…" | Step 1 isn't done yet. |
| "You're sending messages too fast…" | More than 10 messages in a minute. |
| "Daily message limit reached…" | More than 100 messages today (UTC). |
| "Offline mode" banner | The APK was built without the Firebase config secret. |

## 5. (Optional) Auto-deploy the AI server

Today the server only changes when someone deploys it by hand. To redeploy
it automatically whenever its code changes on `main`:

1. Cloudflare → **My Profile** → **API Tokens** → **Create Token** →
   template **Edit Cloudflare Workers** → limit it to this account →
   **Create**. Copy the token.
2. GitHub → **Settings** → **Secrets and variables** → **Actions** →
   **New repository secret** → name `CLOUDFLARE_API_TOKEN`, paste the token.

The **Deploy AI Worker** workflow then type-checks, tests and deploys on
each change. Without the token it just prints a notice.

## Later: Google Play

A Google Play developer account (one-time fee) unlocks two things: publishing
the app, and Firebase App Check with Play Integrity, which lets the app use
Firebase AI Logic instead of the Cloudflare server. See SETUP.md, section 3.
