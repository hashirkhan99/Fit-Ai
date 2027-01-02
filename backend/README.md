# Fit AI local Gemini backend

Use Node.js 24 on Windows. From this folder run:

```powershell
npm ci
npm test
.\Start-FitAI.ps1
```

Enter a fresh Gemini credential at the hidden prompt. Use `-Replace` to replace it. Windows encrypts the local copy for the current account under %LOCALAPPDATA%\FitAI. Other applications running as this Windows user may still access it. Never paste a key into the Flutter app, a Git commit, or a chat.

The service listens only at 127.0.0.1:8787. Keep it running. Use a signed-in Fit AI account on Windows or connect an Android debug device by USB and run `adb reverse tcp:8787 tcp:8787`. Configure Firebase as described in the main README. Run Flutter without a Gemini key. If testing on Android, the debug manifest permits local HTTP only for the loopback address.

The backend verifies Firebase ID tokens for fitai-b36e1. It forwards signed-in requests, including meal photos and chat context, to Gemini. It limits the local service to 30 calls per minute. The server and app model lists must stay in sync.

For phones away from this PC, deploy a separate HTTPS service with a secret manager, per-user quotas and app attestation before building with `--dart-define=FITAI_AI_URL=https://your-service.example`. This local server does not expose a public endpoint.
