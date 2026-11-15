import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/ai_config.dart';
import 'meal_store.dart';

class ChatTurn {
  const ChatTurn(this.fromUser, this.text);
  final bool fromUser;
  final String text;
}

/// Nutrition chat powered by the Gemini REST API.
class AiChatService {
  /// Gives the model the user's profile and recent meals so answers are personal.
  static String systemPrompt(MealStore s) {
    final p = s.profile;
    final meals = s.recent(5);
    final mealLines = meals.isEmpty
        ? 'No meals scanned yet.'
        : meals
            .map((m) =>
                '- ${m.name}: ${m.calories} kcal, protein ${m.protein.round()} g, carbs ${m.carbs.round()} g, fat ${m.fat.round()} g (${m.verdict})')
            .join('\n');
    return '''
You are Fitai AI, a friendly nutrition assistant inside a food-scanning app.
Only talk about food, nutrition, diet, hydration, cooking and healthy habits. If the user asks about anything else, politely steer back to nutrition.
Keep answers short and practical (under 150 words unless asked for more). Use simple bullet points when listing. You may use **bold** for key words.
You are not a doctor. For medical conditions, allergies or eating disorders, suggest speaking to a qualified professional.

About the user:
- Name: ${p.name.isEmpty ? 'unknown' : p.name}
- Age: ${p.age}, height ${p.heightCm.round()} cm, weight ${p.weightKg.round()} kg, BMI ${p.bmi.toStringAsFixed(1)} (${p.bmiLabel})
- Goal: ${p.goal}
- Daily calorie target: ${p.targetKcal} kcal
- Eaten today: ${s.todayCalories} kcal (protein ${s.todayProtein.round()} g, carbs ${s.todayCarbs.round()} g, fat ${s.todayFat.round()} g)
Recent scanned meals:
$mealLines
Use these facts when they are relevant to the question.
''';
  }

  /// Fastest model first. If it is busy or missing, the app moves on immediately.
  static const _fastModel = 'gemini-3.5-flash-lite';

  static List<String> _models() =>
      {_fastModel, kGeminiChatModel, ...kGeminiFallbackModels}.toList();

  /// Streams the answer in pieces, so the first words show up almost immediately.
  static Stream<String> askStream(List<ChatTurn> history, MealStore store) async* {
    if (kGeminiApiKey.isEmpty) {
      throw Exception('Set GEMINI_API_KEY at build time');
    }
    final turns = history.length > 12 ? history.sublist(history.length - 12) : history;
    final body = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt(store)}
        ]
      },
      'contents': [
        for (final t in turns)
          {
            'role': t.fromUser ? 'user' : 'model',
            'parts': [
              {'text': t.text}
            ]
          }
      ],
      'generationConfig': <String, dynamic>{'maxOutputTokens': 1024},
    };

    final models = _models();
    // Round 1: try every model once, moving on instantly when one is busy.
    // Round 2: short pause, then try them all again.
    for (var round = 0; round < 2; round++) {
      for (final model in models) {
        final client = http.Client();
        try {
          final res = await _open(client, model, body);
          var gotText = false;
          await for (final text in _sseText(res)) {
            gotText = true;
            yield text;
          }
          if (gotText) return;
        } on _Retryable {
          // busy: next model
        } on _SkipModel {
          // unknown model name: next model
        } finally {
          client.close();
        }
      }
      if (round == 0) await Future.delayed(const Duration(milliseconds: 1200));
    }
    throw Exception('The AI is very busy right now. Please try again in a minute.');
  }

  /// Non-streaming helper (kept for convenience).
  static Future<String> ask(List<ChatTurn> history, MealStore store) async {
    final b = StringBuffer();
    await for (final t in askStream(history, store)) {
      b.write(t);
    }
    return b.toString().trim();
  }

  static Future<http.StreamedResponse> _open(
      http.Client client, String model, Map<String, dynamic> body) async {
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:streamGenerateContent?alt=sse');

    // Low "thinking" makes answers much faster. If a model rejects it, retry without.
    for (final withThinking in [true, false]) {
      final config = Map<String, dynamic>.from(body['generationConfig'] as Map);
      if (withThinking) config['thinkingConfig'] = {'thinkingLevel': 'low'};
      final req = http.Request('POST', uri)
        ..headers.addAll({
          'Content-Type': 'application/json',
          'x-goog-api-key': kGeminiApiKey,
        })
        ..body = jsonEncode({...body, 'generationConfig': config});

      final http.StreamedResponse res;
      try {
        res = await client.send(req).timeout(const Duration(seconds: 20));
      } on TimeoutException {
        throw _Retryable();
      } catch (_) {
        throw Exception('No internet connection.');
      }
      if (res.statusCode == 200) return res;

      final raw = await res.stream.bytesToString();
      dynamic data;
      try {
        data = jsonDecode(raw);
      } catch (_) {
        data = null;
      }
      final msg = (data is Map && data['error'] is Map)
          ? (data['error']['message'] ?? '').toString()
          : '';
      final low = msg.toLowerCase();

      if (res.statusCode == 400 && withThinking && low.contains('thinking')) continue;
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
    throw _Retryable();
  }

  static Stream<String> _sseText(http.StreamedResponse res) async* {
    await for (final line
        in res.stream.transform(utf8.decoder).transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      dynamic json;
      try {
        json = jsonDecode(payload);
      } catch (_) {
        continue;
      }
      dynamic parts;
      if (json is Map) {
        parts = json['candidates']?[0]?['content']?['parts'];
      }
      if (parts is List) {
        for (final p in parts) {
          if (p is Map && p['text'] is String && p['thought'] != true) {
            yield p['text'] as String;
          }
        }
      }
    }
  }
}

/// The model is busy or rate limited: try the next one.
class _Retryable implements Exception {}

/// The model name does not exist: try the next one.
class _SkipModel implements Exception {}
