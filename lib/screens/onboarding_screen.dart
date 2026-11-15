import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/meal_store.dart';

/// Shown once, right after a new account is created. Three short steps.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  int _step = 0;
  late String _gender;
  late int _age;
  late double _height;
  late double _weight;
  late String _goal;
  late String _activity;
  bool _busy = false;
  String? _error;

  static const _titles = ['About you', 'Your body', 'Your goal'];
  static const _subtitles = [
    'This helps us personalise your calories',
    'Slide to set your height and weight',
    'We will calculate your daily target',
  ];

  @override
  void initState() {
    super.initState();
    final p = MealStore.instance.profile;
    _gender = p.gender;
    _age = p.age.clamp(14, 90).toInt();
    _height = p.heightCm.clamp(120.0, 220.0).toDouble().roundToDouble();
    _weight = p.weightKg.clamp(30.0, 200.0).toDouble().roundToDouble();
    _goal = p.goal;
    _activity = p.activity;
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  int get _kcal => UserProfile.calcKcal(
        gender: _gender,
        age: _age,
        heightCm: _height,
        weightKg: _weight,
        goal: _goal,
        activity: _activity,
      );

  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await MealStore.instance.completeOnboarding(
        gender: _gender,
        age: _age,
        heightCm: _height,
        weightKg: _weight,
        goal: _goal,
        activity: _activity,
      );
      // The auth gate in main.dart opens the app automatically.
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save your details. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _next() {
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _finish();
    }
  }

  // ======================= BUILD =======================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cardWidth = width - 40 > 420 ? 420.0 : width - 40;
    final scale = CurvedAnimation(parent: _intro, curve: Curves.easeOutBack);
    final fade = CurvedAnimation(
        parent: _intro, curve: const Interval(0, 0.5, curve: Curves.easeOut));

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/login_bg.jpg', fit: BoxFit.cover),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.45),
                  Colors.black.withOpacity(0.2),
                  Colors.black.withOpacity(0.55),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: ScaleTransition(
                  scale: scale,
                  child: FadeTransition(
                    opacity: fade,
                    child: SizedBox(width: cardWidth, child: _card()),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card() {
    final radius = BorderRadius.circular(38);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.35), blurRadius: 40, offset: const Offset(0, 20)),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white.withOpacity(0.26), Colors.white.withOpacity(0.08)],
              ),
              border: Border.all(color: Colors.white.withOpacity(0.8), width: 1.8),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Progress
                Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          height: 5,
                          margin: EdgeInsets.only(right: i == 2 ? 0 : 6),
                          decoration: BoxDecoration(
                            color: i <= _step ? const Color(0xFFB4D98F) : Colors.white24,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Text('STEP ${_step + 1} OF 3',
                    style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFB4D98F))),
                const SizedBox(height: 8),
                Text(_titles[_step],
                    style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: Colors.white)),
                const SizedBox(height: 4),
                Text(_subtitles[_step],
                    style: const TextStyle(fontSize: 14.5, color: Colors.white)),
                const SizedBox(height: 22),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(begin: const Offset(0.08, 0), end: Offset.zero)
                          .animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(key: ValueKey(_step), child: _stepBody()),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Colors.white, fontSize: 13)),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    if (_step > 0) ...[
                      GestureDetector(
                        onTap: _busy ? null : () => setState(() => _step--),
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.10),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: Colors.white.withOpacity(0.65), width: 1.2),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(child: _nextButton()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _nextButton() {
    return GestureDetector(
      onTap: _busy ? null : _next,
      child: Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFFB4C66E), Color(0xFF4B7A12)]),
          border: Border.all(color: Colors.white.withOpacity(0.75), width: 1.2),
          boxShadow: [
            BoxShadow(
                color: const Color(0xFF4B7A12).withOpacity(0.45),
                blurRadius: 20,
                offset: const Offset(0, 8)),
          ],
        ),
        child: _busy
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
            : Text(_step == 2 ? 'Finish' : 'Next',
                style: const TextStyle(
                    color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
      ),
    );
  }

  // ======================= STEPS =======================

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('Gender'),
            Row(
              children: [
                Expanded(child: _tile('Male', Icons.male_rounded, _gender == 'Male',
                    () => setState(() => _gender = 'Male'))),
                const SizedBox(width: 12),
                Expanded(child: _tile('Female', Icons.female_rounded, _gender == 'Female',
                    () => setState(() => _gender = 'Female'))),
              ],
            ),
            const SizedBox(height: 22),
            _slider('Age', '$_age', 'years', _age.toDouble(), 14, 90,
                (v) => setState(() => _age = v.round())),
          ],
        );
      case 1:
        final tmp = UserProfile()
          ..heightCm = _height
          ..weightKg = _weight;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _slider('Height', _height.round().toString(), 'cm', _height, 120, 220,
                (v) => setState(() => _height = v.roundToDouble())),
            const SizedBox(height: 20),
            _slider('Weight', _weight.round().toString(), 'kg', _weight, 30, 200,
                (v) => setState(() => _weight = v.roundToDouble())),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.10),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.monitor_heart_rounded, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text('BMI ${tmp.bmi.toStringAsFixed(1)}  |  ${tmp.bmiLabel}',
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5)),
                ],
              ),
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _label('What do you want?'),
            for (final g in UserProfile.goals) ...[
              _tile(
                g,
                g == 'Lose weight'
                    ? Icons.trending_down_rounded
                    : (g == 'Build muscle'
                        ? Icons.fitness_center_rounded
                        : Icons.favorite_rounded),
                _goal == g,
                () => setState(() => _goal = g),
                wide: true,
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            _label('How active are you?'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in UserProfile.activities.keys)
                  GestureDetector(
                    onTap: () => setState(() => _activity = a),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: _activity == a
                            ? const Color(0xFFB4D98F).withOpacity(0.35)
                            : Colors.white.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _activity == a
                              ? const Color(0xFFB4D98F)
                              : Colors.white.withOpacity(0.5),
                          width: 1.2,
                        ),
                      ),
                      child: Text(a,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.22),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withOpacity(0.25)),
              ),
              child: Column(
                children: [
                  const Text('Your daily target',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5)),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$_kcal',
                          style: const TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFB4D98F))),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 7, left: 6),
                        child: Text('kcal',
                            style: TextStyle(color: Colors.white70, fontSize: 14)),
                      ),
                    ],
                  ),
                  const Text('You can change this anytime in Profile',
                      style: TextStyle(color: Colors.white54, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        );
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(t,
            style: const TextStyle(
                color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
      );

  Widget _tile(String label, IconData icon, bool selected, VoidCallback onTap,
      {bool wide = false}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: wide ? 52 : 72,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFB4D98F).withOpacity(0.35)
              : Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? const Color(0xFFB4D98F) : Colors.white.withOpacity(0.5),
            width: 1.2,
          ),
        ),
        child: wide
            ? Row(
                children: [
                  Icon(icon, color: Colors.white, size: 22),
                  const SizedBox(width: 12),
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  const Spacer(),
                  if (selected)
                    const Icon(Icons.check_circle_rounded, color: Color(0xFFB4D98F), size: 20),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 26),
                  const SizedBox(height: 4),
                  Text(label,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
                ],
              ),
      ),
    );
  }

  Widget _slider(String label, String value, String unit, double v, double min, double max,
      ValueChanged<double> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(label,
                style: const TextStyle(
                    color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(value,
                style: const TextStyle(
                    color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900, height: 1)),
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 4),
              child: Text(unit, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: const Color(0xFFB4D98F),
            inactiveTrackColor: Colors.white24,
            thumbColor: Colors.white,
            overlayColor: const Color(0xFFB4D98F).withOpacity(0.2),
            trackHeight: 5,
          ),
          child: Slider(
            value: v.clamp(min, max).toDouble(),
            min: min,
            max: max,
            divisions: (max - min).round(),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
