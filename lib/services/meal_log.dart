import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'gemini_client.dart';
import 'meal_store.dart';
import 'plan_reminders.dart';
import 'plan_service.dart';

/// What happened to one planned meal on one day.
enum SlotState { upcoming, dueNow, missed, eaten, other, skipped }

class SlotLog {
  const SlotLog(this.status, this.at, this.note, this.kcal);
  final String status; // eaten / other / skipped
  final DateTime at;
  final String note; // what was eaten instead
  final int kcal;
}

String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// The meal diary against the AI meal schedule:
///   users/{uid}/meal_log/{yyyy-MM-dd}   { "0": {status, at, note, kcal}, ... }
/// The slot number is the meal's place in that day's menu (sorted by time).
class MealLog extends ChangeNotifier {
  MealLog._();
  static final MealLog instance = MealLog._();

  /// A planned meal still counts as "due" this long after its time.
  static const grace = Duration(minutes: 90);

  String? _uid;
  StreamSubscription? _sub;
  final Map<String, Map<int, SlotLog>> _days = {};

  CollectionReference<Map<String, dynamic>> get _col =>
      FirebaseFirestore.instance.collection('users').doc(_uid).collection('meal_log');

  void attach(String uid) {
    if (_uid == uid) return;
    detach(silent: true);
    _uid = uid;
    _sub = _col
        .orderBy(FieldPath.documentId, descending: true)
        .limit(40)
        .snapshots()
        .listen(_onSnap, onError: (e) => debugPrint('Meal log listener error: $e'));
  }

  void detach({bool silent = false}) {
    _sub?.cancel();
    _sub = null;
    _uid = null;
    _days.clear();
    if (!silent) notifyListeners();
  }

  void _onSnap(QuerySnapshot<Map<String, dynamic>> snap) {
    _days.clear();
    for (final doc in snap.docs) {
      final slots = <int, SlotLog>{};
      doc.data().forEach((k, v) {
        final i = int.tryParse(k);
        if (i == null || v is! Map) return;
        final at = v['at'];
        slots[i] = SlotLog(
          (v['status'] ?? 'eaten').toString(),
          at is Timestamp ? at.toDate() : DateTime.now(),
          (v['note'] ?? '').toString(),
          v['kcal'] is num ? (v['kcal'] as num).round() : 0,
        );
      });
      _days[doc.id] = slots;
    }
    notifyListeners();
  }

  SlotLog? log(DateTime day, int slot) => _days[dayKey(day)]?[slot];

  /// Slots already logged per day, used so reminders skip meals you logged.
  Set<String> get loggedKeys => {
        for (final e in _days.entries)
          for (final s in e.value.keys) '${e.key}#$s',
      };

  SlotState state(DateTime day, int slot, PlanMeal meal, [DateTime? now]) {
    final l = log(day, slot);
    if (l != null) {
      switch (l.status) {
        case 'skipped':
          return SlotState.skipped;
        case 'other':
          return SlotState.other;
        default:
          return SlotState.eaten;
      }
    }
    now ??= DateTime.now();
    final at = DateTime(day.year, day.month, day.day, meal.hour, meal.minute);
    if (now.isBefore(at.subtract(const Duration(minutes: 30)))) return SlotState.upcoming;
    if (now.isBefore(at.add(grace))) return SlotState.dueNow;
    return SlotState.missed;
  }

  // ---------------- Logging ----------------

  Future<void> _write(DateTime day, int slot, Map<String, dynamic> v) async {
    if (_uid == null) throw Exception('Please log in first.');
    // Show it straight away; Firestore confirms in the background.
    final key = dayKey(day);
    (_days[key] ??= {})[slot] = SlotLog(
      v['status'] as String,
      DateTime.now(),
      (v['note'] ?? '') as String,
      (v['kcal'] ?? 0) as int,
    );
    notifyListeners();
    PlanReminders.cancelFollowUp(day, slot).catchError((_) {});
    await _col.doc(key).set({
      '$slot': {...v, 'at': FieldValue.serverTimestamp()},
    }, SetOptions(merge: true));
  }

  /// "I ate it": logs the planned meal and adds it to the food diary.
  Future<void> ateAsPlanned(DateTime day, int slot, PlanMeal meal, FitnessPlan plan) async {
    final kcal = meal.kcal > 0 ? meal.kcal : (plan.calories / 4).round();
    // Split the meal's calories the same way as the plan's daily macros.
    final pK = plan.protein * 4.0, cK = plan.carbs * 4.0, fK = plan.fat * 9.0;
    final total = pK + cK + fK;
    double grams(double part, double perG) => total <= 0 ? 0 : kcal * part / total / perG;
    await _write(day, slot, {'status': 'eaten', 'note': meal.idea, 'kcal': kcal});
    await MealStore.instance.add(Meal(
      name: '${meal.label}: ${meal.idea}',
      calories: kcal,
      protein: grams(pK, 4),
      carbs: grams(cK, 4),
      fat: grams(fK, 9),
      score: 8,
      verdict: 'Consume',
      feedback: 'From your AI meal schedule.',
      time: _timeFor(day, meal),
    ));
  }

  /// "I ate something else": the AI estimates it from the text, then it is
  /// logged against the slot (or as an extra snack when [slot] is null).
  Future<Meal> ateSomethingElse(DateTime day, int? slot, String text, {PlanMeal? meal}) async {
    final m = await estimate(text, time: meal != null ? _timeFor(day, meal) : null);
    if (slot != null) {
      await _write(day, slot, {'status': 'other', 'note': m.name, 'kcal': m.calories});
    }
    await MealStore.instance.add(m);
    return m;
  }

  Future<void> skip(DateTime day, int slot) =>
      _write(day, slot, {'status': 'skipped', 'note': '', 'kcal': 0});

  /// Removes a log so the slot is open again.
  Future<void> undo(DateTime day, int slot) async {
    if (_uid == null) return;
    _days[dayKey(day)]?.remove(slot);
    notifyListeners();
    await _col.doc(dayKey(day)).set({'$slot': FieldValue.delete()}, SetOptions(merge: true));
  }

  DateTime _timeFor(DateTime day, PlanMeal meal) {
    final planned = DateTime(day.year, day.month, day.day, meal.hour, meal.minute);
    final now = DateTime.now();
    // Logged today around meal time: use the real time.
    return dayKey(day) == dayKey(now) && now.isAfter(planned) ? now : planned;
  }

  /// Text like "2 roti, chicken karahi, 1 glass lassi" -> a diary meal.
  static Future<Meal> estimate(String text, {DateTime? time}) async {
    final p = MealStore.instance.profile;
    final json = await GeminiClient.json(
      [
        {
          'text': '''
You are a nutritionist inside the Fitai app. The user ate this (their own words, any language):
"$text"
Estimate it with typical home portions (desi portions if the food is South Asian).
Reply with ONLY valid JSON:
{"dish_name": "short clean English name", "estimated_calories": 0, "macros": {"protein_g": 0, "carbs_g": 0, "fat_g": 0}, "score_out_of_10": 0, "recommendation": "Consume", "ai_feedback": "one short, kind tip for a person whose goal is ${p.goal}"}
"recommendation" is one of Consume, Moderate, Avoid. If it is not food, use dish_name "Not food" and 0 calories.'''
        }
      ],
      models: GeminiClient.fastFirst,
      maxTokens: 512,
      timeout: const Duration(seconds: 30),
    );
    final m = Meal.fromAnalysis(json, Uint8List(0));
    if (m.name == 'Not food') throw Exception('That does not look like food. Try again.');
    return Meal(
      name: m.name,
      calories: m.calories,
      protein: m.protein,
      carbs: m.carbs,
      fat: m.fat,
      score: m.score,
      verdict: m.verdict,
      feedback: m.feedback,
      time: time ?? DateTime.now(),
    );
  }
}
