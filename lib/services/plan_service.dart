import 'body_scan_service.dart';
import 'gemini_client.dart';
import 'meal_store.dart';

// ======================= PLAN MODELS =======================

List<String> _strings(dynamic v) => v is List
    ? v.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList()
    : <String>[];

List<Map<String, dynamic>> _maps(dynamic v) => v is List
    ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
    : <Map<String, dynamic>>[];

int _int(dynamic v, [int fallback = 0]) =>
    v is num ? v.round() : int.tryParse('$v') ?? fallback;

/// "18:30" -> (18, 30). Bad input gives the fallback time.
(int, int) parseTime(String t, [(int, int) fallback = (18, 0)]) {
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(t.trim());
  if (m == null) return fallback;
  final h = int.parse(m.group(1)!), min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return fallback;
  return (h, min);
}

String formatTime(int h, int m) =>
    '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

/// One line such as "Eggs - high protein, keeps you full".
class PlanItem {
  const PlanItem(this.item, this.why);
  final String item;
  final String why;

  factory PlanItem.fromJson(Map<String, dynamic> j) =>
      PlanItem((j['item'] ?? j['name'] ?? '').toString(), (j['why'] ?? '').toString());
}

class PlanMeal {
  const PlanMeal(this.time, this.label, this.idea, [this.kcal = 0]);
  final String time; // "08:00"
  final String label; // Breakfast
  final String idea;
  final int kcal; // rough calories of this meal (0 = unknown)

  int get hour => parseTime(time, (8, 0)).$1;
  int get minute => parseTime(time, (8, 0)).$2;

  factory PlanMeal.fromJson(Map<String, dynamic> j) {
    final (h, m) = parseTime((j['time'] ?? '').toString(), (8, 0));
    return PlanMeal(
      formatTime(h, m),
      (j['label'] ?? 'Meal').toString(),
      (j['idea'] ?? '').toString(),
      _int(j['kcal']),
    );
  }
}

class PlanExercise {
  const PlanExercise(this.name, this.sets, this.minutes, this.how);
  final String name;
  final String sets; // "3 x 12"
  final int minutes; // rough time it takes, used to space reminders
  final String how;

  factory PlanExercise.fromJson(Map<String, dynamic> j) => PlanExercise(
        (j['name'] ?? 'Exercise').toString(),
        (j['sets'] ?? '').toString(),
        _int(j['minutes'], 5).clamp(1, 60).toInt(),
        (j['how'] ?? '').toString(),
      );
}

class PlanDay {
  const PlanDay(this.day, this.rest, this.focus, this.exercises);
  final String day; // Monday..Sunday
  final bool rest;
  final String focus;
  final List<PlanExercise> exercises;

  int get minutes => exercises.fold(0, (s, e) => s + e.minutes + 1);

  factory PlanDay.fromJson(Map<String, dynamic> j) {
    final ex = _maps(j['exercises']).map(PlanExercise.fromJson).take(5).toList();
    return PlanDay(
      (j['day'] ?? '').toString(),
      j['rest'] == true || ex.isEmpty,
      (j['focus'] ?? '').toString(),
      ex,
    );
  }
}

/// The AI fitness plan, plus the user's reminder settings.
class FitnessPlan {
  FitnessPlan({
    required this.raw,
    required this.createdAt,
    this.remindWorkouts = false,
    this.remindMeals = false,
    String? workoutTime,
  }) : workoutTime = workoutTime ?? (raw['workout_time'] ?? '18:00').toString();

  final Map<String, dynamic> raw;
  final DateTime createdAt;
  bool remindWorkouts;
  bool remindMeals;
  String workoutTime; // "18:00", when reminders start each workout day

  String get summary => (raw['summary'] ?? '').toString();
  int get calories => _int(raw['daily_calories']);
  int get protein => _int(raw['protein_g']);
  int get carbs => _int(raw['carbs_g']);
  int get fat => _int(raw['fat_g']);
  double get water {
    final w = raw['water_litres'];
    return w is num ? w.toDouble() : double.tryParse('$w') ?? 0;
  }

  List<PlanItem> get eat => _maps(raw['eat']).map(PlanItem.fromJson).toList();
  List<PlanItem> get limit => _maps(raw['limit']).map(PlanItem.fromJson).toList();
  List<PlanItem> get doExercises => _maps(raw['do_exercises']).map(PlanItem.fromJson).toList();
  List<PlanItem> get avoidExercises =>
      _maps(raw['avoid_exercises']).map(PlanItem.fromJson).toList();
  List<PlanMeal> get meals => _maps(raw['meals']).map(PlanMeal.fromJson).take(5).toList();

  /// The menu for one weekday (1 = Monday). Uses the AI's 7-day menu when it
  /// has one, otherwise the single-day meals. Always sorted by time.
  List<PlanMeal> mealsFor(int weekday) {
    var list = meals;
    final weekMenu = _maps(raw['meal_week']);
    final key = kPlanWeekDays[(weekday - 1) % 7].substring(0, 3).toLowerCase();
    for (final d in weekMenu) {
      if ((d['day'] ?? '').toString().toLowerCase().startsWith(key)) {
        final m = _maps(d['meals']).map(PlanMeal.fromJson).take(5).toList();
        if (m.isNotEmpty) list = m;
        break;
      }
    }
    // Fill in missing calories from the daily target so totals still work.
    final known = list.fold<int>(0, (s, m) => s + m.kcal);
    if (known == 0 && list.isNotEmpty && calories > 0) {
      final each = (calories / list.length).round();
      list = [for (final m in list) PlanMeal(m.time, m.label, m.idea, each)];
    }
    list.sort((a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    return list;
  }

  bool get hasWeekMenu => _maps(raw['meal_week']).isNotEmpty;
  List<String> get tips => _strings(raw['tips']);

  /// Always seven days, Monday first, even if the AI skipped or reordered some.
  List<PlanDay> get week {
    final days = _maps(raw['week']).map(PlanDay.fromJson).toList();
    PlanDay forName(String name) {
      final key = name.substring(0, 3).toLowerCase();
      for (final d in days) {
        if (d.day.toLowerCase().startsWith(key)) {
          return PlanDay(name, d.rest, d.focus, d.exercises);
        }
      }
      return PlanDay(name, true, 'Rest and light walking', const []);
    }

    return [for (final name in kPlanWeekDays) forName(name)];
  }

  int get workoutDays => week.where((d) => !d.rest).length;
}

const kPlanWeekDays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

// ======================= SERVICE =======================

/// Builds a full diet + exercise plan from the profile, the saved body scan
/// and recent meals.
class PlanService {
  static const _schema = '''
{
  "summary": "2 short sentences: what this plan focuses on and why",
  "daily_calories": 2000,
  "protein_g": 120,
  "carbs_g": 220,
  "fat_g": 60,
  "water_litres": 2.5,
  "eat": [{"item": "Eggs", "why": "short reason"}],
  "limit": [{"item": "Sugary drinks", "why": "short reason"}],
  "do_exercises": [{"item": "Brisk walking", "why": "short reason"}],
  "avoid_exercises": [{"item": "Jump squats", "why": "short reason"}],
  "meals": [{"time": "08:00", "label": "Breakfast", "idea": "2 boiled eggs, 1 chapati, cucumber", "kcal": 420}],
  "meal_week": [
    {"day": "Monday", "meals": [{"time": "08:00", "label": "Breakfast", "idea": "2 boiled eggs, 1 chapati, cucumber", "kcal": 420}]}
  ],
  "workout_time": "18:00",
  "week": [
    {
      "day": "Monday",
      "rest": false,
      "focus": "Lower body + walk",
      "exercises": [
        {"name": "Chair squats", "sets": "3 x 12", "minutes": 6, "how": "one short form cue"}
      ]
    }
  ],
  "tips": ["one practical habit"]
}''';

  static String _prompt(BodyReport? scan, DateTime? scanTime) {
    final s = MealStore.instance;
    final p = s.profile;
    final meals = s.recent(8);
    final mealText = meals.isEmpty
        ? 'No meals logged yet.'
        : meals.map((m) => '${m.name} (${m.calories} kcal, score ${m.score}/10)').join('; ');

    String scanText = 'No body scan saved yet. Plan from the profile only.';
    if (scan != null) {
      final issues = scan.issues.map((i) => '${i.title} (${i.severity})').join(', ');
      scanText = '''
Saved body scan${scanTime != null ? ' from ${scanTime.toIso8601String().substring(0, 10)}' : ''}:
- build: ${scan.buildType.isEmpty ? 'unknown' : scan.buildType}, body fat level: ${scan.bodyFat.isEmpty ? 'unknown' : scan.bodyFat}
- posture score: ${scan.score}/100, overall score: ${scan.overall}/100
- posture issues: ${issues.isEmpty ? 'none noted' : issues}
- health priorities: ${scan.priorities.join('; ')}
- things the scan said to avoid: ${scan.avoid.join('; ')}
- note: ${scan.buildNote}
- see a professional: ${scan.seeProfessional.isEmpty ? 'no' : scan.seeProfessional}''';
    }

    return '''
You are a certified fitness coach and nutritionist inside the Fitai app.
Make ONE complete, realistic weekly plan for this person. Reply with ONLY valid JSON in exactly this shape (no markdown, no extra text):
$_schema

The person:
- ${p.gender}, age ${p.age}, height ${p.heightCm.round()} cm, weight ${p.weightKg.round()} kg, BMI ${p.bmi.toStringAsFixed(1)} (${p.bmiLabel})
- goal: "${p.goal}", activity: "${p.activity}", app calorie target: ${p.targetKcal} kcal
$scanText
Recent meals: $mealText

Rules:
- "daily_calories" should stay close to the app target (${p.targetKcal}) unless the scan clearly says otherwise. Macros in grams must add up to roughly those calories.
- Food advice must be easy to buy and cook. If the recent meals look South Asian (roti, rice, daal, biryani, etc.), use desi foods and portions people actually eat.
- "eat": 6-8 foods to eat more of. "limit": 4-6 foods to cut down. "do_exercises": 4-6 exercise types that suit this body. "avoid_exercises": 3-4 moves to avoid for now, with the reason (joints, posture issue, injury risk).
- "meals": 3 to 5 meals for one typical day with times in 24-hour "HH:MM", a concrete idea with portions, and "kcal" for that meal.
- "meal_week": exactly 7 entries, Monday to Sunday, each with the same meal times and labels as "meals" but a DIFFERENT, varied menu every day (no dish repeated more than twice in the week). Each day's "kcal" must add up to about "daily_calories". Keep "idea" under 14 words.
- "week": exactly 7 entries, Monday to Sunday. Use 3-5 workout days and at least 1 rest day ("rest": true, empty "exercises"). Each workout day has 3-5 exercises; "minutes" is the time that exercise takes including its sets.
- Exercises need no gym unless the goal is "Build muscle"; then gym moves are fine. If posture issues were found, include 1 corrective exercise on most workout days.
- For higher body weight prefer low-impact, joint-friendly moves. No crash diets, no supplements, no medicines.
- "workout_time" is a sensible default start time in "HH:MM" for this person's workouts.
- Keep every text field under 18 words. Be encouraging, never shaming.
- If the scan says to see a professional, put that advice first in "tips".
''';
  }

  static Future<FitnessPlan> generate({BodyReport? scan, DateTime? scanTime}) async {
    final json = await GeminiClient.json(
      [
        {'text': _prompt(scan, scanTime)}
      ],
      models: GeminiClient.smartFirst,
      maxTokens: 8192,
      timeout: const Duration(seconds: 75),
    );
    if (_maps(json['week']).isEmpty) {
      throw Exception('The AI returned an incomplete plan. Please try again.');
    }
    return FitnessPlan(raw: json, createdAt: DateTime.now());
  }
}
