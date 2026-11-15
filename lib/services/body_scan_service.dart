import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../config/ai_config.dart';
import 'meal_store.dart';

// ======================= RESULT MODELS =======================

class PostureIssue {
  const PostureIssue({
    required this.area,
    required this.title,
    required this.severity,
    required this.detail,
    required this.fix,
    required this.x,
    required this.y,
  });

  final String area; // e.g. "Head and neck"
  final String title; // e.g. "Forward head posture"
  final String severity; // mild | moderate | notable
  final String detail;
  final String fix;
  final double x; // 0..1 from the left of the photo
  final double y; // 0..1 from the top of the photo

  factory PostureIssue.fromJson(Map<String, dynamic> j) => PostureIssue(
        area: (j['area'] ?? '').toString(),
        title: (j['title'] ?? 'Posture note').toString(),
        severity: _severity(j['severity']),
        detail: (j['detail'] ?? '').toString(),
        fix: (j['fix'] ?? '').toString(),
        x: _frac(j['x']),
        y: _frac(j['y']),
      );
}

class ExerciseTip {
  const ExerciseTip({
    required this.name,
    required this.target,
    required this.sets,
    required this.why,
  });

  final String name;
  final String target;
  final String sets;
  final String why;

  factory ExerciseTip.fromJson(Map<String, dynamic> j) => ExerciseTip(
        name: (j['name'] ?? 'Exercise').toString(),
        target: (j['target'] ?? '').toString(),
        sets: (j['sets'] ?? '').toString(),
        why: (j['why'] ?? '').toString(),
      );
}

class BodyReport {
  const BodyReport({
    required this.valid,
    required this.photoIssue,
    required this.summary,
    required this.score,
    required this.strengths,
    required this.issues,
    required this.exercises,
    required this.avoid,
    required this.seeProfessional,
    required this.buildType,
    required this.buildNote,
    required this.bodyFat,
    required this.overall,
    required this.priorities,
  });

  final bool valid;
  final String photoIssue;
  final String summary;
  final int score; // 0-100 posture score
  final List<String> strengths;
  final List<PostureIssue> issues;
  final List<ExerciseTip> exercises;
  final List<String> avoid;
  final String seeProfessional;
  final String buildType; // underweight | lean | average | athletic | overweight | obese
  final String buildNote;
  final String bodyFat; // low | healthy | slightly high | high | very high (rough visual estimate)
  final int overall; // 0-100 general fitness and health outlook
  final List<String> priorities;

  factory BodyReport.fromJson(Map<String, dynamic> j) {
    List<T> list<T>(dynamic v, T Function(Map<String, dynamic>) f) {
      if (v is List) {
        return v.whereType<Map>().map((m) => f(Map<String, dynamic>.from(m))).toList();
      }
      return <T>[];
    }

    List<String> strings(dynamic v) {
      if (v is List) {
        return v.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList();
      }
      return <String>[];
    }

    final score = j['posture_score'];
    final overallRaw = j['overall_score'];
    return BodyReport(
      valid: j['valid_photo'] != false,
      photoIssue: (j['photo_issue'] ?? '').toString(),
      summary: (j['summary'] ?? '').toString(),
      score: (score is num ? score.round() : int.tryParse('$score') ?? 0).clamp(0, 100).toInt(),
      strengths: strings(j['strengths']),
      issues: list(j['posture_issues'], PostureIssue.fromJson),
      exercises: list(j['exercises'], ExerciseTip.fromJson),
      avoid: strings(j['avoid']),
      seeProfessional: (j['see_professional'] ?? '').toString(),
      buildType: (j['build'] ?? '').toString().trim().toLowerCase(),
      buildNote: (j['build_note'] ?? '').toString(),
      bodyFat: (j['body_fat_level'] ?? '').toString().trim().toLowerCase(),
      overall: (overallRaw is num ? overallRaw.round() : int.tryParse('$overallRaw') ?? 0)
          .clamp(0, 100)
          .toInt(),
      priorities: strings(j['health_priorities']),
    );
  }
}

String _severity(dynamic v) {
  final s = (v ?? '').toString().toLowerCase();
  if (s.startsWith('not') || s.startsWith('sev') || s.startsWith('high')) return 'notable';
  if (s.startsWith('mod')) return 'moderate';
  return 'mild';
}

double _frac(dynamic v) {
  final n = v is num ? v.toDouble() : double.tryParse('$v') ?? 0.5;
  return n.clamp(0.0, 1.0).toDouble();
}

// ======================= SERVICE =======================

/// Sends one full-body photo to Gemini and returns posture, exercises and things to avoid.
/// The photo is only sent for analysis. Fitai does not store it.
class BodyScanService {
  static const _schema = '''
{
  "valid_photo": true,
  "photo_issue": "",
  "summary": "2 short sentences about overall posture",
  "posture_score": 0,
  "build": "overweight",
  "body_fat_level": "high",
  "build_note": "1-2 plain sentences about the visible body composition and what it means for health",
  "overall_score": 0,
  "health_priorities": ["most important health focus"],
  "strengths": ["short good point"],
  "posture_issues": [
    {
      "area": "Head and neck",
      "title": "Forward head posture",
      "severity": "mild",
      "detail": "what is visible and why it matters",
      "fix": "one simple fix",
      "x": 0.5,
      "y": 0.12
    }
  ],
  "exercises": [
    { "name": "Chin tucks", "target": "Neck", "sets": "3 x 10", "why": "short reason" }
  ],
  "avoid": ["habit or movement to avoid"],
  "see_professional": ""
}''';

  static String _prompt() {
    final p = MealStore.instance.profile;
    return '''
You are a friendly posture and fitness coach inside the Fitai app.
The user sent ONE full-body photo. Analyse only what is visible: posture, alignment, symmetry and visible muscle balance.
Reply with ONLY valid JSON in exactly this shape (no markdown, no extra text):
$_schema

Rules:
- If no person is clearly visible, or the body is not fully in frame (head to feet), set "valid_photo" to false, explain in "photo_issue" what to change (stand about 2 metres back, full body, fitted clothes, front view), and leave the other fields empty.
- Give an honest visual body assessment, as a coach would:
  - "build" is exactly one of: underweight, lean, average, athletic, overweight, obese.
  - "body_fat_level" is exactly one of: low, healthy, slightly high, high, very high. It is a rough visual estimate. Never give a body-fat percentage or an exact weight.
  - "overall_score" (0-100) is the general fitness and health outlook from visible body composition, posture and muscle tone. It must be consistent with "build" (for example an obese build should not score above 60).
  - If the person is overweight or obese, say so plainly and kindly in "build_note", explain why it matters for health (joints, heart, energy), and put realistic, gradual goals in "health_priorities" (for example steady walking, a small calorie deficit, strength training). No crash diets.
  - The profile numbers below belong to the app user and are probably the same person. If what you see clearly disagrees with them, trust what you see.
- Be direct but respectful. Never comment on attractiveness, never insult, never shame. Keep the focus on health.
- You cannot diagnose. Use words like "appears" or "may". If something could be a medical concern (for example clearly uneven shoulders or hips, or a visible spine curve), say so gently in "see_professional" and suggest a physiotherapist or doctor.
- If the person looks under 18, give only general posture and activity advice: leave "build", "body_fat_level" and "build_note" as empty strings, set "overall_score" from posture only, and give no weight-loss or muscle-building plans.
- "x" and "y" are the approximate position of each issue on the photo as fractions from 0 to 1 (x from the left edge, y from the top edge).
- "severity" is one of: mild, moderate, notable.
- "posture_score" is 0 to 100 (100 is ideal posture).
- At most 4 posture_issues, 4 exercises, 3 avoid items and 3 strengths. Keep every text field under 20 words.
- Exercises must suit the user profile and the build you see, be doable at home or in a gym, and include sets and reps or time. For higher body weight prefer joint-friendly, low-impact options (walking, cycling, swimming, chair squats, wall push-ups) and put high-impact moves in "avoid".

User profile: ${p.gender}, age ${p.age}, height ${p.heightCm.round()} cm, weight ${p.weightKg.round()} kg, goal "${p.goal}", activity "${p.activity}".
''';
  }

  static String _mime(Uint8List b) {
    if (b.length > 12) {
      if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return 'image/png';
      if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57) {
        return 'image/webp';
      }
    }
    return 'image/jpeg';
  }

  static const _fastModel = 'gemini-3.5-flash-lite';

  static Future<BodyReport> analyze(Uint8List photo) async {
    if (kGeminiApiKey.startsWith('PASTE')) {
      throw Exception('Add your Gemini API key in lib/config/ai_config.dart');
    }
    final body = {
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': _prompt()},
            {
              'inlineData': {'mimeType': _mime(photo), 'data': base64Encode(photo)}
            },
          ],
        }
      ],
      'generationConfig': {
        'maxOutputTokens': 2048,
        'responseMimeType': 'application/json',
      },
    };

    // Fastest model first; if it is busy, move on immediately instead of waiting.
    final models = {_fastModel, kGeminiChatModel, ...kGeminiFallbackModels}.toList();
    for (var round = 0; round < 2; round++) {
      for (final model in models) {
        try {
          return await _call(model, body);
        } on _Retryable {
          // busy: next model
        } on _SkipModel {
          // unknown model: next model
        }
      }
      if (round == 0) await Future.delayed(const Duration(milliseconds: 1200));
    }
    throw Exception('The AI is very busy right now. Please try again in a minute.');
  }

  static Future<BodyReport> _call(String model, Map<String, dynamic> body,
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
          .timeout(const Duration(seconds: 45));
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
        return _call(model, body, thinking: false); // this model rejects the setting
      }
      if (const [429, 500, 502, 503, 504].contains(res.statusCode) ||
          low.contains('high demand') ||
          low.contains('overloaded')) {
        throw _Retryable();
      }
      if (res.statusCode == 404) throw _SkipModel();
      if (res.statusCode == 400 && low.contains('api key')) {
        throw Exception('The Gemini API key is not valid. Check lib/config/ai_config.dart.');
      }
      throw Exception(msg.isNotEmpty ? msg : 'AI error (${res.statusCode}).');
    }

    dynamic parts;
    if (data is Map) {
      parts = data['candidates']?[0]?['content']?['parts'];
      final block = data['promptFeedback']?['blockReason'];
      if (parts == null && block != null) {
        throw Exception('The AI could not analyse this photo. Try a different photo.');
      }
    }
    if (parts is List) {
      final text = parts
          .where((p) => p is Map && p['text'] is String && p['thought'] != true)
          .map((p) => p['text'] as String)
          .join()
          .trim();
      if (text.isNotEmpty) {
        try {
          final json = jsonDecode(_clean(text));
          if (json is Map) return BodyReport.fromJson(Map<String, dynamic>.from(json));
        } catch (_) {
          throw _Retryable(); // broken JSON: ask again
        }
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
