import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/ai_config.dart';

/// One place that talks to Gemini and returns parsed JSON.
/// If a model is busy or missing it moves on to the next one, so a single
/// overloaded model never breaks a feature.
class GeminiClient {
  static const fastModel = 'gemini-3.5-flash-lite';

  /// Fastest first: good for photo checks.
  static List<String> get fastFirst =>
      {fastModel, kGeminiChatModel, ...kGeminiFallbackModels}.toList();

  /// Strongest first: good for long answers such as a weekly plan.
  static List<String> get smartFirst =>
      {kGeminiChatModel, ...kGeminiFallbackModels, fastModel}.toList();

  static String mimeOf(Uint8List b) {
    if (b.length > 12) {
      if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return 'image/png';
      if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57) {
        return 'image/webp';
      }
    }
    return 'image/jpeg';
  }

  /// A prompt part with an image attached.
  static Map<String, dynamic> imagePart(Uint8List bytes) => {
        'inlineData': {'mimeType': mimeOf(bytes), 'data': base64Encode(bytes)}
      };

  /// Sends [parts] and returns the JSON object the model replied with.
  static Future<Map<String, dynamic>> json(
    List<Map<String, dynamic>> parts, {
    List<String>? models,
    int maxTokens = 2048,
    Duration timeout = const Duration(seconds: 40),
  }) async {
    if (kGeminiApiKey.isEmpty) {
      throw Exception('Set GEMINI_API_KEY at build time');
    }
    final body = {
      'contents': [
        {'role': 'user', 'parts': parts}
      ],
      'generationConfig': {
        'maxOutputTokens': maxTokens,
        'responseMimeType': 'application/json',
      },
    };
    final list = models ?? fastFirst;
    for (var round = 0; round < 2; round++) {
      for (final model in list) {
        try {
          return await _call(model, body, timeout);
        } on _Retryable {
          // busy or broken answer: next model
        } on _SkipModel {
          // unknown model: next model
        }
      }
      if (round == 0) await Future.delayed(const Duration(milliseconds: 1200));
    }
    throw Exception('The AI is very busy right now. Please try again in a minute.');
  }

  static Future<Map<String, dynamic>> _call(
      String model, Map<String, dynamic> body, Duration timeout,
      {bool thinking = true}) async {
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
    // Low "thinking" makes the answer much faster.
    final config = Map<String, dynamic>.from(body['generationConfig'] as Map);
    if (thinking) config['thinkingConfig'] = {'thinkingLevel': 'low'};
    final sendBody = {...body, 'generationConfig': config};
    final http.Response res;
    try {
      res = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': kGeminiApiKey,
            },
            body: jsonEncode(sendBody),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw _Retryable();
    } catch (_) {
      throw Exception('No internet connection.');
    }

    dynamic data;
    try {
      data = jsonDecode(utf8.decode(res.bodyBytes));
    } catch (_) {
      data = null;
    }

    if (res.statusCode != 200) {
      final msg = (data is Map && data['error'] is Map)
          ? (data['error']['message'] ?? '').toString()
          : '';
      final low = msg.toLowerCase();
      if (res.statusCode == 400 && thinking && low.contains('thinking')) {
        return _call(model, body, timeout, thinking: false); // model rejects the setting
      }
      if (const [429, 500, 502, 503, 504].contains(res.statusCode) ||
          low.contains('high demand') ||
          low.contains('overloaded')) {
        throw _Retryable();
      }
      if (res.statusCode == 404) throw _SkipModel();
      if (res.statusCode == 400 && low.contains('api key')) {
        throw Exception('The Gemini API key is not valid. Check GEMINI_API_KEY.');
      }
      throw Exception(msg.isNotEmpty ? msg : 'AI error (${res.statusCode}).');
    }

    dynamic parts;
    if (data is Map) {
      parts = data['candidates']?[0]?['content']?['parts'];
      final block = data['promptFeedback']?['blockReason'];
      if (parts == null && block != null) {
        throw Exception('The AI could not handle this request. Try again with a different photo.');
      }
    }
    if (parts is List) {
      final text = parts
          .where((p) => p is Map && p['text'] is String && p['thought'] != true)
          .map((p) => p['text'] as String)
          .join()
          .trim();
      if (text.isNotEmpty) {
        dynamic json;
        try {
          json = jsonDecode(_clean(text));
        } catch (_) {
          throw _Retryable(); // broken or cut-off JSON: ask again
        }
        if (json is Map) return Map<String, dynamic>.from(json);
      }
    }
    throw _Retryable();
  }

  static String _clean(String t) {
    var s = t.trim();
    if (s.startsWith('```')) {
      s = s.replaceFirst(RegExp(r'^```[a-zA-Z]*'), '').replaceFirst(RegExp(r'```$'), '');
    }
    return s.trim();
  }
}

class _Retryable implements Exception {}

class _SkipModel implements Exception {}
