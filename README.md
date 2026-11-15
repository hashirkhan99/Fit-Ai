# fitai

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Local configuration

Use your own Firebase project. Run `flutterfire configure` locally and keep your generated configuration out of commits. The checked-in Android google-services.json contains a placeholder. If using the supplied Dart options, set FIREBASE_WEB_API_KEY, FIREBASE_ANDROID_API_KEY, FIREBASE_IOS_API_KEY, FIREBASE_MACOS_API_KEY and FIREBASE_WINDOWS_API_KEY for the platforms you use.

For local development put GEMINI_API_KEY and optional GOOGLE_PLACES_API_KEY in a private JSON object outside the repository. Run `flutter run --dart-define-from-file=/path/to/fitai.local.json`. Do not distribute builds containing private keys. Use a server-side proxy for production.
