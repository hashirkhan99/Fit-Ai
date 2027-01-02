import 'package:fitai/services/ai_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Mobile AI requests go to the HTTPS Worker without credentials in URLs', () {
    for (final stream in [true, false]) {
      final uri = AiBackend.endpoint('gemini-3.5-flash-lite', stream: stream);
      expect(uri.origin, 'https://fitai-b36e1.goldview-alerts.workers.dev');
      expect(uri.path, '/ai');
      expect(uri.queryParameters, {
        'model': 'gemini-3.5-flash-lite',
        'stream': stream ? '1' : '0',
      });
    }
  });
}
