import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

const kDefaultAvatarUrl =
    'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=400&auto=format&fit=crop&q=80';

double _num(dynamic v) =>
    v is num ? v.toDouble() : (double.tryParse(v?.toString() ?? '') ?? 0);

/// Shrinks a photo so it fits comfortably inside a Firestore document (1 MB limit).
/// For production, upload full images to Firebase Storage instead.
Future<Uint8List> _thumbnail(Uint8List bytes, int width) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
  final frame = await codec.getNextFrame();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<Uint8List> makeThumbnail(Uint8List bytes, int width) => _thumbnail(bytes, width);

/// One scanned meal.
class Meal {
  const Meal({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.score,
    required this.verdict,
    required this.feedback,
    required this.time,
    this.imageUrl,
    this.imageBytes,
  });

  final String name;
  final int calories;
  final double protein, carbs, fat;
  final int score; // 0-10
  final String verdict; // Consume / Moderate / Avoid
  final String feedback;
  final DateTime time;
  final String? imageUrl;
  final Uint8List? imageBytes;

  /// Builds a Meal from the map returned by GeminiService.analyzeMeal().
  factory Meal.fromAnalysis(Map<String, dynamic> a, Uint8List bytes) {
    final macros = a['macros'] is Map
        ? Map<String, dynamic>.from(a['macros'] as Map)
        : <String, dynamic>{};
    return Meal(
      name: (a['dish_name'] ?? 'Unknown dish').toString(),
      calories: _num(a['estimated_calories']).round(),
      protein: _num(macros['protein_g']),
      carbs: _num(macros['carbs_g']),
      fat: _num(macros['fat_g']),
      score: _num(a['score_out_of_10']).round().clamp(0, 10).toInt(),
      verdict: (a['recommendation'] ?? 'Moderate').toString(),
      feedback: (a['ai_feedback'] ?? '').toString(),
      time: DateTime.now(),
      imageBytes: bytes,
    );
  }

  /// Builds a Meal from a Firestore document.
  factory Meal.fromDoc(Map<String, dynamic> d, Uint8List? image) {
    final t = d['time'];
    return Meal(
      name: (d['name'] ?? 'Meal').toString(),
      calories: _num(d['calories']).round(),
      protein: _num(d['protein']),
      carbs: _num(d['carbs']),
      fat: _num(d['fat']),
      score: _num(d['score']).round().clamp(0, 10).toInt(),
      verdict: (d['verdict'] ?? 'Moderate').toString(),
      feedback: (d['feedback'] ?? '').toString(),
      time: t is Timestamp ? t.toDate() : DateTime.now(),
      imageBytes: image,
    );
  }

  /// Converts the meal to a Firestore document (with a small photo thumbnail).
  Future<Map<String, dynamic>> toDoc() async {
    String? thumb;
    if (imageBytes != null) {
      try {
        thumb = base64Encode(await _thumbnail(imageBytes!, 280));
      } catch (e) {
        debugPrint('Thumbnail failed: $e');
      }
    }
    return {
      'name': name,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'score': score,
      'verdict': verdict,
      'feedback': feedback,
      'time': Timestamp.fromDate(time),
      if (thumb != null) 'thumb': thumb,
    };
  }
}

class UserProfile {
  String name = '';
  String email = '';
  int age = 24;
  double heightCm = 175;
  double weightKg = 72;
  String goal = 'Stay fit';
  String gender = 'Male'; // Male / Female
  String activity = 'Lightly active';
  int targetKcal = 2200;
  int streak = 0;
  Uint8List? avatarBytes; // chosen profile photo (null = default)

  void reset() {
    name = '';
    email = '';
    age = 24;
    heightCm = 175;
    weightKg = 72;
    goal = 'Stay fit';
    gender = 'Male';
    activity = 'Lightly active';
    targetKcal = 2200;
    streak = 0;
    avatarBytes = null;
  }

  /// Null when the user has not chosen a photo yet.
  ImageProvider? get avatarImage =>
      avatarBytes != null ? MemoryImage(avatarBytes!) : null;

  String get firstName {
    final n = name.trim();
    return n.isEmpty ? 'there' : n.split(' ').first;
  }

  double get bmi {
    final m = heightCm / 100;
    return m <= 0 ? 0 : weightKg / (m * m);
  }

  String get bmiLabel {
    final b = bmi;
    if (b < 18.5) return 'Underweight';
    if (b < 25) return 'Healthy';
    if (b < 30) return 'Overweight';
    return 'Obese';
  }

  Color get bmiColor {
    final b = bmi;
    if (b < 18.5) return const Color(0xFF64B5F6);
    if (b < 25) return const Color(0xFF90D06B);
    if (b < 30) return Colors.orangeAccent;
    return Colors.redAccent;
  }

  double get healthyMinKg => 18.5 * (heightCm / 100) * (heightCm / 100);
  double get healthyMaxKg => 24.9 * (heightCm / 100) * (heightCm / 100);

  static const goals = ['Lose weight', 'Stay fit', 'Build muscle'];
  static const activities = {
    'Mostly sitting': 1.3,
    'Lightly active': 1.5,
    'Very active': 1.7,
  };

  /// Daily calories from the Mifflin-St Jeor formula, activity level and goal.
  static int calcKcal({
    required String gender,
    required int age,
    required double heightCm,
    required double weightKg,
    required String goal,
    required String activity,
  }) {
    final bmr = 10 * weightKg + 6.25 * heightCm - 5 * age + (gender == 'Female' ? -161 : 5);
    var kcal = bmr * (activities[activity] ?? 1.5);
    if (goal == 'Lose weight') kcal -= 500;
    if (goal == 'Build muscle') kcal += 300;
    final floor = gender == 'Female' ? 1200.0 : 1500.0;
    if (kcal < floor) kcal = floor;
    return (kcal / 50).round() * 50;
  }

  int get suggestedKcal => calcKcal(
        gender: gender,
        age: age,
        heightCm: heightCm,
        weightKg: weightKg,
        goal: goal,
        activity: activity,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'goal': goal,
        'gender': gender,
        'activity': activity,
        'targetKcal': targetKcal,
      };
}

class Insight {
  const Insight(this.icon, this.title, this.text, this.color);
  final IconData icon;
  final String title;
  final String text;
  final Color color;
}

/// Shared app state, synced with Cloud Firestore.
///
/// Database layout:
///   users/{uid}                 name, email, age, heightCm, weightKg, goal, targetKcal, avatar
///   users/{uid}/meals/{mealId}  name, calories, protein, carbs, fat, score, verdict,
///                               feedback, time, thumb
class MealStore extends ChangeNotifier {
  MealStore._();
  static final MealStore instance = MealStore._();

  final UserProfile profile = UserProfile();
  final List<Meal> _meals = []; // newest first
  final Map<String, Uint8List?> _thumbs = {}; // decoded photo cache per meal id

  String? _uid;
  String? _avatarB64;
  String? _avatarSmallB64; // 96px avatar copied onto posts and stories
  bool _loading = false;
  bool? _onboarded; // null = not known yet
  String? _loadError; // set when the profile could not be read
  Timer? _onboardTimer;
  StreamSubscription? _userSub;
  StreamSubscription? _mealSub;

  bool get loading => _loading;

  /// null while loading, false when the first-time questions are still needed.
  bool? get onboarded => _onboarded;
  String? get loadError => _loadError;

  /// Tries to load the profile again (used by the Retry button).
  Future<void> retry() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    await detach(silent: true);
    await attach(u);
  }
  String? get uid => _uid;
  String? get avatarSmall => _avatarSmallB64;
  List<Meal> get meals => List.unmodifiable(_meals);
  List<Meal> recent([int n = 4]) => _meals.take(n).toList();

  DocumentReference<Map<String, dynamic>> get _userRef =>
      FirebaseFirestore.instance.collection('users').doc(_uid);

  // ---------------- Session ----------------

  /// Starts listening to this user's data. Called when someone signs in.
  Future<void> attach(User user) async {
    if (_uid == user.uid) return;
    await detach(silent: true);
    _uid = user.uid;
    profile.email = user.email ?? '';
    final dn = user.displayName?.trim() ?? '';
    profile.name = dn.isNotEmpty ? dn : (user.email?.split('@').first ?? 'Friend');
    _loading = true;
    _onboarded = null;
    _loadError = null;
    // If the profile cannot be read, show an error instead of silently skipping setup.
    _onboardTimer?.cancel();
    _onboardTimer = Timer(const Duration(seconds: 12), () {
      if (_onboarded == null) {
        _loadError = 'Could not load your profile. Check your internet connection and '
            'that the Firestore rules are published.';
        notifyListeners();
      }
    });
    notifyListeners();

    _userSub = _userRef.snapshots().listen(_onUser, onError: (e) {
      debugPrint('User listener error: $e');
      _loadError = 'Could not read your profile:\n$e';
      notifyListeners();
    });
    _mealSub = _userRef
        .collection('meals')
        .orderBy('time', descending: true)
        .limit(50)
        .snapshots()
        .listen(_onMeals, onError: (e) {
      debugPrint('Meals listener error: $e');
      _loading = false;
      notifyListeners();
    });
  }

  /// Stops listening and clears local data. Called on sign out.
  Future<void> detach({bool silent = false}) async {
    await _userSub?.cancel();
    await _mealSub?.cancel();
    _userSub = null;
    _mealSub = null;
    _uid = null;
    _avatarB64 = null;
    _avatarSmallB64 = null;
    _onboardTimer?.cancel();
    _onboarded = null;
    _loadError = null;
    _meals.clear();
    _thumbs.clear();
    profile.reset();
    _loading = false;
    if (!silent) notifyListeners();
  }

  void _onUser(DocumentSnapshot<Map<String, dynamic>> snap) {
    final d = snap.data();
    if (d == null) {
      _createUserDoc();
      return;
    }
    final name = (d['name'] ?? '').toString().trim();
    if (name.isNotEmpty) profile.name = name;
    final email = (d['email'] ?? '').toString();
    if (email.isNotEmpty) profile.email = email;
    final age = _num(d['age']).round();
    if (age > 0) profile.age = age;
    final h = _num(d['heightCm']);
    if (h > 0) profile.heightCm = h;
    final w = _num(d['weightKg']);
    if (w > 0) profile.weightKg = w;
    final goal = (d['goal'] ?? '').toString();
    if (goal.isNotEmpty) profile.goal = goal;
    final k = _num(d['targetKcal']).round();
    if (k > 0) profile.targetKcal = k;
    final gender = (d['gender'] ?? '').toString();
    if (gender == 'Male' || gender == 'Female') profile.gender = gender;
    final activity = (d['activity'] ?? '').toString();
    if (UserProfile.activities.containsKey(activity)) profile.activity = activity;
    _onboarded = d['onboarded'] == true;
    _loadError = null;

    final av = d['avatar'];
    if (av is String && av.isNotEmpty) {
      if (av != _avatarB64) {
        try {
          profile.avatarBytes = base64Decode(av);
          _avatarB64 = av;
        } catch (_) {}
      }
    } else {
      _avatarB64 = null;
      profile.avatarBytes = null;
    }
    final sm = d['avatarSmall'];
    _avatarSmallB64 = (sm is String && sm.isNotEmpty) ? sm : null;
    notifyListeners();
  }

  /// Creates the user document only if it does not exist yet.
  Future<void> _createUserDoc() async {
    final uid = _uid;
    if (uid == null) return;
    final ref = _userRef;
    try {
      await FirebaseFirestore.instance.runTransaction((t) async {
        final s = await t.get(ref);
        if (!s.exists) {
          t.set(ref, {
            ...profile.toMap(),
            'createdAt': FieldValue.serverTimestamp(),
          });
        }
      });
    } catch (e) {
      debugPrint('Could not create user doc: $e');
    }
  }

  void _onMeals(QuerySnapshot<Map<String, dynamic>> snap) {
    _meals.clear();
    for (final doc in snap.docs) {
      final d = doc.data();
      final img = _thumbs.putIfAbsent(doc.id, () {
        final b = d['thumb'];
        if (b is String && b.isNotEmpty) {
          try {
            return base64Decode(b);
          } catch (_) {}
        }
        return null;
      });
      _meals.add(Meal.fromDoc(d, img));
    }
    profile.streak = _streak();
    _loading = false;
    notifyListeners();
  }

  int _streak() {
    final days = _meals
        .map((m) => DateTime(m.time.year, m.time.month, m.time.day))
        .toSet();
    final now = DateTime.now();
    var day = DateTime(now.year, now.month, now.day);
    if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
    var n = 0;
    while (days.contains(day)) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return n;
  }

  // ---------------- Writes ----------------

  /// Saves a meal to Firestore. The meals listener updates the UI automatically.
  Future<void> add(Meal m) async {
    if (_uid == null) return;
    final doc = await m.toDoc();
    await _userRef.collection('meals').add(doc);
  }

  /// Saves the first-time answers and lets the user into the app.
  Future<void> completeOnboarding({
    required String gender,
    required int age,
    required double heightCm,
    required double weightKg,
    required String goal,
    required String activity,
  }) async {
    profile
      ..gender = gender
      ..age = age
      ..heightCm = heightCm
      ..weightKg = weightKg
      ..goal = goal
      ..activity = activity;
    profile.targetKcal = profile.suggestedKcal;

    if (_uid != null) {
      try {
        await _userRef
            .set({...profile.toMap(), 'onboarded': true}, SetOptions(merge: true))
            .timeout(const Duration(seconds: 10));
      } on TimeoutException {
        // Offline: Firestore sends it as soon as the connection is back.
      }
    }
    _onboarded = true;
    notifyListeners();
  }

  void updateProfile(void Function(UserProfile p) change) {
    change(profile);
    notifyListeners();
    if (_uid == null) return;
    _userRef.set(profile.toMap(), SetOptions(merge: true)).catchError((e) {
      debugPrint('Profile save failed: $e');
    });
  }

  void setAvatar(Uint8List? bytes) {
    profile.avatarBytes = bytes;
    notifyListeners();
    if (_uid == null) return;
    () async {
      try {
        if (bytes == null) {
          _avatarB64 = null;
          _avatarSmallB64 = null;
          await _userRef.set({
            'avatar': FieldValue.delete(),
            'avatarSmall': FieldValue.delete(),
          }, SetOptions(merge: true));
        } else {
          final b64 = base64Encode(await _thumbnail(bytes, 360));
          final small = base64Encode(await _thumbnail(bytes, 96));
          _avatarB64 = b64;
          _avatarSmallB64 = small;
          await _userRef.set({'avatar': b64, 'avatarSmall': small}, SetOptions(merge: true));
        }
      } catch (e) {
        debugPrint('Avatar save failed: $e');
      }
    }();
  }

  // ---------------- Today's numbers ----------------

  List<Meal> get today {
    final n = DateTime.now();
    return _meals
        .where((m) =>
            m.time.year == n.year && m.time.month == n.month && m.time.day == n.day)
        .toList();
  }

  int get todayCalories => today.fold(0, (s, m) => s + m.calories);
  double get todayProtein => today.fold(0.0, (s, m) => s + m.protein);
  double get todayCarbs => today.fold(0.0, (s, m) => s + m.carbs);
  double get todayFat => today.fold(0.0, (s, m) => s + m.fat);

  // Daily macro goals derived from the calorie target (25% / 50% / 25%).
  double get proteinGoal => profile.targetKcal * 0.25 / 4;
  double get carbsGoal => profile.targetKcal * 0.50 / 4;
  double get fatGoal => profile.targetKcal * 0.25 / 9;

  double get avgScore => _meals.isEmpty
      ? 0
      : _meals.fold<int>(0, (s, m) => s + m.score) / _meals.length;

  List<Insight> insights() {
    const green = Color(0xFF90D06B);
    const orange = Colors.orangeAccent;
    final out = <Insight>[];
    final t = profile.targetKcal;
    final cal = todayCalories;

    if (today.isEmpty) {
      out.add(const Insight(Icons.restaurant_rounded, 'Nothing logged today',
          'Scan your first meal to start tracking today.', orange));
    } else if (cal > t) {
      out.add(Insight(Icons.local_fire_department_rounded, 'Over your target',
          'You are ${cal - t} kcal above your daily goal. Pick a lighter next meal.', orange));
    } else {
      out.add(Insight(Icons.bolt_rounded, '${t - cal} kcal left today',
          'Enough room for one balanced meal. Add protein and vegetables.', green));
    }

    if (cal > 0) {
      final share = todayProtein * 4 / cal;
      if (share < 0.2) {
        out.add(const Insight(Icons.egg_alt_rounded, 'Protein is low',
            'Protein is under 20% of today\'s calories. Try eggs, fish, lentils or chicken.', orange));
      } else {
        out.add(const Insight(Icons.fitness_center_rounded, 'Protein on track',
            'Your protein share is healthy, good for muscle and fullness.', green));
      }
    }

    final r = recent(4);
    if (r.isNotEmpty) {
      final avg = r.fold<int>(0, (s, m) => s + m.score) / r.length;
      if (avg >= 7) {
        out.add(Insight(Icons.eco_rounded, 'High meal quality',
            'Your last ${r.length} meals average ${avg.toStringAsFixed(1)}/10. Keep it up.', green));
      } else {
        out.add(Insight(Icons.warning_amber_rounded, 'Meal quality is slipping',
            'Your last ${r.length} meals average ${avg.toStringAsFixed(1)}/10. Swap one for something fresh.', orange));
      }
    }

    out.add(Insight(
      Icons.monitor_heart_rounded,
      'BMI ${profile.bmi.toStringAsFixed(1)}: ${profile.bmiLabel}',
      profile.bmiLabel == 'Healthy'
          ? 'You are inside the healthy range for your height.'
          : 'Healthy range for your height is ${profile.healthyMinKg.toStringAsFixed(0)}-${profile.healthyMaxKg.toStringAsFixed(0)} kg.',
      profile.bmiColor,
    ));
    return out;
  }
}
