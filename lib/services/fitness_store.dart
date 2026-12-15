import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'body_scan_service.dart';
import 'meal_log.dart';
import 'meal_store.dart';
import 'plan_reminders.dart';
import 'plan_service.dart';

/// A body scan the user chose to keep on their profile.
class SavedScan {
  const SavedScan({required this.id, required this.report, required this.time, this.thumb});
  final String id;
  final BodyReport report;
  final DateTime time;
  final Uint8List? thumb;
}

/// The user's saved body scans and AI plan, synced with Firestore.
///
///   users/{uid}/body_scans/{id}   report (AI JSON), time, thumb
///   users/{uid}/plan/current      plan (AI JSON), createdAt, reminder settings
class FitnessStore extends ChangeNotifier {
  FitnessStore._();
  static final FitnessStore instance = FitnessStore._();

  String? _uid;
  StreamSubscription? _scanSub;
  StreamSubscription? _planSub;
  SavedScan? _latest;
  int _scanCount = 0;
  FitnessPlan? _plan;
  bool _planLoaded = false;
  bool _generating = false;
  String? _reminderKey; // what the phone's reminders were last built from

  /// Lets widget tests show screens with a sample plan, without Firestore.
  @visibleForTesting
  void debugSetPlan(FitnessPlan plan) {
    _plan = plan;
    _planLoaded = true;
    notifyListeners();
  }

  SavedScan? get latestScan => _latest;
  int get scanCount => _scanCount;
  FitnessPlan? get plan => _plan;
  bool get planLoaded => _planLoaded;
  bool get generating => _generating;

  DocumentReference<Map<String, dynamic>> get _user =>
      FirebaseFirestore.instance.collection('users').doc(_uid);
  DocumentReference<Map<String, dynamic>> get _planRef => _user.collection('plan').doc('current');

  // ---------------- Session ----------------

  void attach(String uid) {
    if (_uid == uid) return;
    detach(silent: true);
    _uid = uid;
    MealLog.instance.attach(uid);
    _scanSub = _user
        .collection('body_scans')
        .orderBy('time', descending: true)
        .limit(20)
        .snapshots()
        .listen(_onScans, onError: (e) => debugPrint('Body scans listener error: $e'));
    _planSub = _planRef.snapshots().listen(_onPlan, onError: (e) {
      debugPrint('Plan listener error: $e');
      _planLoaded = true;
      notifyListeners();
    });
  }

  void detach({bool silent = false}) {
    final wasSignedIn = _uid != null;
    _scanSub?.cancel();
    _planSub?.cancel();
    _scanSub = null;
    _planSub = null;
    _uid = null;
    MealLog.instance.detach(silent: silent);
    _latest = null;
    _scanCount = 0;
    _plan = null;
    _planLoaded = false;
    _reminderKey = null;
    // Reminders belong to the signed-in person: clear them on logout.
    if (wasSignedIn) PlanReminders.cancelAll().catchError((_) {});
    if (!silent) notifyListeners();
  }

  void _onScans(QuerySnapshot<Map<String, dynamic>> snap) {
    _scanCount = snap.docs.length;
    _latest = null;
    if (snap.docs.isNotEmpty) {
      final doc = snap.docs.first;
      final d = doc.data();
      final r = d['report'];
      if (r is Map) {
        Uint8List? thumb;
        final t = d['thumb'];
        if (t is String && t.isNotEmpty) {
          try {
            thumb = base64Decode(t);
          } catch (_) {}
        }
        final time = d['time'];
        _latest = SavedScan(
          id: doc.id,
          report: BodyReport.fromJson(Map<String, dynamic>.from(r)),
          time: time is Timestamp ? time.toDate() : DateTime.now(),
          thumb: thumb,
        );
      }
    }
    notifyListeners();
  }

  void _onPlan(DocumentSnapshot<Map<String, dynamic>> snap) {
    _planLoaded = true;
    final d = snap.data();
    final raw = d?['plan'];
    if (d == null || raw is! Map) {
      _plan = null;
    } else {
      final created = d['createdAt'];
      _plan = FitnessPlan(
        raw: Map<String, dynamic>.from(raw),
        createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
        remindWorkouts: d['remindWorkouts'] == true,
        remindMeals: d['remindMeals'] == true,
        workoutTime: d['workoutTime'] as String?,
      );
      _syncReminders();
    }
    notifyListeners();
  }

  /// Keeps this phone's reminders in step with the saved plan (for example
  /// after logging in on a new phone). Never asks for permission by itself.
  String _keyFor(FitnessPlan p) => '${p.createdAt.millisecondsSinceEpoch}|${p.remindWorkouts}|'
      '${p.remindMeals}|${p.workoutTime}|${dayKey(DateTime.now())}';

  /// Rebuilds reminders if the plan, settings or day changed. Meal reminders
  /// cover the next 7 days, so this runs whenever the app is opened.
  void refreshReminders() => _syncReminders();

  void _syncReminders() {
    final p = _plan;
    if (p == null) return;
    final key = _keyFor(p);
    if (key == _reminderKey) return;
    _reminderKey = key;
    PlanReminders.apply(p, logged: MealLog.instance.loggedKeys).catchError((e) {
      debugPrint('Could not schedule plan reminders: $e');
      return 0;
    });
  }

  // ---------------- Body scans ----------------

  /// Saves a scan to the profile so the AI plan can use it.
  Future<void> saveScan(BodyReport report, Uint8List photo) async {
    if (_uid == null) throw Exception('Please log in first.');
    String? thumb;
    try {
      thumb = base64Encode(await makeThumbnail(photo, 240));
    } catch (_) {}
    await _user.collection('body_scans').add({
      'report': report.raw,
      'time': FieldValue.serverTimestamp(),
      'thumb': ?thumb,
    });
  }

  Future<void> deleteScan(String id) async {
    if (_uid == null) return;
    await _user.collection('body_scans').doc(id).delete();
  }

  // ---------------- Plan ----------------

  /// Asks the AI for a new plan from the profile and the latest saved scan,
  /// then saves it. Reminder settings from the old plan are kept.
  Future<void> generatePlan() async {
    if (_uid == null) throw Exception('Please log in first.');
    if (_generating) return;
    _generating = true;
    notifyListeners();
    try {
      final scan = _latest;
      final plan = await PlanService.generate(scan: scan?.report, scanTime: scan?.time);
      final old = _plan;
      await _planRef.set({
        'plan': plan.raw,
        'createdAt': FieldValue.serverTimestamp(),
        'basedOnScan': scan?.id,
        'remindWorkouts': old?.remindWorkouts ?? false,
        'remindMeals': old?.remindMeals ?? false,
        'workoutTime': plan.workoutTime,
      });
    } finally {
      _generating = false;
      notifyListeners();
    }
  }

  /// Turns reminders on or off. Returns how many reminders are now set,
  /// or -1 if notification permission was refused.
  Future<int> setReminders({bool? workouts, bool? meals, String? workoutTime}) async {
    final p = _plan;
    if (p == null || _uid == null) return 0;
    final turningOn = (workouts == true && !p.remindWorkouts) || (meals == true && !p.remindMeals);
    if (turningOn && !await PlanReminders.requestPermission()) return -1;

    p.remindWorkouts = workouts ?? p.remindWorkouts;
    p.remindMeals = meals ?? p.remindMeals;
    p.workoutTime = workoutTime ?? p.workoutTime;
    notifyListeners();

    final count = await PlanReminders.apply(p, logged: MealLog.instance.loggedKeys);
    _reminderKey = _keyFor(p);
    await _planRef.set({
      'remindWorkouts': p.remindWorkouts,
      'remindMeals': p.remindMeals,
      'workoutTime': p.workoutTime,
    }, SetOptions(merge: true));
    return count;
  }
}
