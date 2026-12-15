import 'dart:typed_data';
import 'gemini_client.dart';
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
    this.how = '',
    this.level = '',
    this.videoQuery = '',
  });

  final String name;
  final String target;
  final String sets;
  final String why;
  final String how; // one form cue
  final String level; // easy / medium / hard
  final String videoQuery; // YouTube search for a good tutorial

  factory ExerciseTip.fromJson(Map<String, dynamic> j) => ExerciseTip(
        name: (j['name'] ?? 'Exercise').toString(),
        target: (j['target'] ?? '').toString(),
        sets: (j['sets'] ?? '').toString(),
        why: (j['why'] ?? '').toString(),
        how: (j['how'] ?? '').toString(),
        level: (j['level'] ?? '').toString().toLowerCase(),
        videoQuery: (j['video_query'] ?? '').toString(),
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
    this.raw = const {},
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

  /// The AI answer as received, so the report can be saved and rebuilt later.
  final Map<String, dynamic> raw;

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
      raw: j,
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
    { "name": "Chin tucks", "target": "Neck", "sets": "3 x 10", "why": "short reason", "how": "one form cue", "level": "easy", "video_query": "chin tucks forward head posture physiotherapist tutorial" }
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
- At most 4 posture_issues, 5 exercises, 3 avoid items and 3 strengths. Order exercises from most to least important for this body.
- "level" is one of easy, medium, hard. "how" is one short form cue. "video_query" is a short English YouTube search that finds a clear tutorial from a physiotherapist or certified coach for exactly this exercise (include words like "proper form", "physiotherapist" or "beginner tutorial"). Keep every text field under 20 words.
- Exercises must suit the user profile and the build you see, be doable at home or in a gym, and include sets and reps or time. For higher body weight prefer joint-friendly, low-impact options (walking, cycling, swimming, chair squats, wall push-ups) and put high-impact moves in "avoid".

User profile: ${p.gender}, age ${p.age}, height ${p.heightCm.round()} cm, weight ${p.weightKg.round()} kg, goal "${p.goal}", activity "${p.activity}".
''';
  }

  static Future<BodyReport> analyze(Uint8List photo) async {
    final json = await GeminiClient.json([
      {'text': _prompt()},
      GeminiClient.imagePart(photo),
    ]);
    return BodyReport.fromJson(json);
  }
}
