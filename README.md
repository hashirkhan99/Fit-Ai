# Fit AI

[Open Fit AI](https://fitai-b36e1.goldview-alerts.workers.dev/) to track meals and workouts, scan food photos, and use nutrition chat. Sign in before using AI. The service sends AI requests, including any attached images and meal context, to Gemini.

## Build the Android app

Install Flutter and the Android SDK (compile SDK 37), then run:

```sh
flutter pub get
flutter build apk --release
```

The universal APK is at `build/app/outputs/flutter-apk/app-release.apk`. This project uses the local Android debug signing certificate for test distribution. For an update, keep the same signing certificate and increase the version code. Use a dedicated upload key before publishing to the Play Store.

Android reads the Firebase client configuration in `android/app/google-services.json`. A build from this source uses the shared Fit AI project and Cloudflare backend. No Gemini credential is needed to build or run the app. Email sign-in is available. Google sign-in on a build signed with a different certificate requires registering that certificate with the Firebase project owner.

## AI and hosting

The Android client sends a Firebase ID token over HTTPS to the [Cloudflare Worker](cloud/README.md). The Worker checks the token, limits calls per account, and reads the Gemini credential from a server-side secret. Web clients call the same origin. Do not pass Gemini keys to Flutter. Gym search defaults to OpenStreetMap.

For an independent deployment, use your own Firebase project and update the Firebase project ID and allowed issuer in the Worker. Set your own HTTPS endpoint with `--dart-define=FITAI_AI_URL=https://your-service.example`. For [local development](backend/README.md), use `--dart-define=FITAI_AI_URL=http://127.0.0.1:8787` and USB port forwarding on Android. Other platforms use the Firebase options in `lib/firebase_options.dart`.
