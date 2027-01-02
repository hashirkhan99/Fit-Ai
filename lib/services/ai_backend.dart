import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';

class AiBackend {
  static Uri endpoint(String model, {required bool stream}) {
    const base = String.fromEnvironment('FITAI_AI_URL',
        defaultValue: 'https://fitai-b36e1.goldview-alerts.workers.dev');
    final uri = kIsWeb ? Uri.parse(Uri.base.origin) : Uri.parse(base);
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' && uri.host == '127.0.0.1')) {
      throw StateError('Use HTTPS for a remote AI backend.');
    }
    return uri.replace(path: '/ai', queryParameters: {
      'model': model,
      'stream': stream ? '1' : '0',
    });
  }

  static Future<Map<String, String>> headers() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sign in to use Fit AI.');
    }
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }
}
