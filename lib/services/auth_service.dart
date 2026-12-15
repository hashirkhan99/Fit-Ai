import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Thin wrapper around Firebase Authentication.
class AuthService {
  static FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Uid of the signed-in user, or '' when nobody is signed in.
  static String get currentUid => _auth.currentUser?.uid ?? '';

  static Future<void> signIn(String email, String password) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  static Future<void> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) return;
    await user.updateDisplayName(name.trim());
    // Make sure the real name lands in the database (MealStore creates the
    // document too, with merge this always ends up with the right name).
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': name.trim(),
        'email': email.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  /// Google sign-in through Firebase's built-in provider flow (no extra package).
  static Future<void> signInWithGoogle() async {
    final provider = GoogleAuthProvider()..addScope('email');
    if (kIsWeb) {
      // Browsers use a pop-up window (signInWithProvider is not available on web).
      await _auth.signInWithPopup(provider);
    } else {
      await _auth.signInWithProvider(provider);
    }
  }

  /// True when the user simply closed the Google window.
  static bool isCancelled(Object e) =>
      e is FirebaseAuthException &&
      const {
        'canceled',
        'cancelled',
        'web-context-canceled',
        'web-context-cancelled',
        'popup-closed-by-user',
        'cancelled-popup-request',
        'user-cancelled',
      }.contains(e.code);

  static Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  static Future<void> signOut() => _auth.signOut();

  /// Turns Firebase errors into short messages for the UI.
  static String message(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'invalid-email':
          return 'That email address looks invalid.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
        case 'INVALID_LOGIN_CREDENTIALS':
          // Firebase gives the same answer for "no such account" and
          // "wrong password", and for accounts made with Google (no password).
          return 'Email or password is not correct. If you joined with Google, tap '
              '"Continue with Google". Forgot it? Tap "Forgot password?" to set a new one.';
        case 'email-already-in-use':
          return 'An account already exists for this email.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
        case 'network-request-failed':
          return 'No internet connection.';
        case 'too-many-requests':
          return 'Too many attempts. Please try again later.';
        case 'user-disabled':
          return 'This account has been disabled.';
        case 'operation-not-allowed':
          return 'This sign-in method is not enabled in Firebase yet.';
        case 'popup-blocked':
          return 'Your browser blocked the Google window. Allow pop-ups and try again.';
        case 'unauthorized-domain':
          return 'This web address is not authorized. In Firebase: Authentication > Settings > Authorized domains.';
        case 'account-exists-with-different-credential':
          return 'An account already exists with this email using another sign-in method.';
        default:
          final msg = (e.message ?? '').toLowerCase();
          if (msg.contains('certificate hash') || msg.contains('public encryption key') ||
              msg.contains('generic idp')) {
            return 'Google sign-in is not set up for this phone build yet. Add your SHA-1 and SHA-256 fingerprints in Firebase (Project settings > Your apps > Add fingerprint), then download google-services.json again.';
          }
          return e.message ?? 'Something went wrong. Please try again.';
      }
    }
    final detail = e.toString();
    return 'Something went wrong. ${detail.length > 140 ? detail.substring(0, 140) : detail}';
  }
}
