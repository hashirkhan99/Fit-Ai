# Fit AI on Cloudflare

The production site is https://fitai-b36e1.goldview-alerts.workers.dev/ and the same Worker handles POST /ai. The browser sends its Firebase ID token to its own origin. The Worker verifies the token against Google public keys for fitai-b36e1. The rate limit is 12 authenticated requests per minute per UID per Cloudflare location. This is not a global spending cap.

## Deploy from the project root

Use a JSON file outside Git containing only FIREBASE_WEB_API_KEY for the Firebase web app. This Firebase client identifier is visible in the browser. Never include the Gemini credential or Places credentials in this file.

```powershell
flutter pub get
flutter build web --release --dart-define-from-file=C:\path\to\web.json
Set-Location cloud
npm ci
node --test worker.test.js
npx wrangler login
npx wrangler deploy
```

For first setup or rotation use the Cloudflare dashboard to set GEMINI_API_KEY as a Secret on fitai-b36e1, or run `npx wrangler secret put GEMINI_API_KEY` from the cloud folder and follow the hidden prompt. Do not put the value on the command line. Keep the Worker hostname in Firebase Authentication authorized domains.

The smoke check uses the installed Chrome browser on Windows. Run `node smoke.mjs` to write a login screenshot under the current user's temporary folder. For an end-to-end check, sign in and send a short non-sensitive question to the AI chat.
