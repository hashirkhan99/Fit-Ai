import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../services/fitness_store.dart';
import '../services/meal_store.dart';
import '../views/hub_view.dart';
import '../widgets/glass_widgets.dart';
import '../services/meal_log.dart';
import '../services/plan_service.dart';
import 'gyms_screen.dart';
import 'meal_schedule_screen.dart';
import 'plan_screen.dart';

const _blue = Color(0xFF64B5F6);
const _pink = Color(0xFFE57AB8);
const _purple = Color(0xFFB39DDB);
/// Profile + stats screen (kept as `AnalyticsScreen` so main.dart needs no rename).
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: AnimatedBuilder(
        animation: MealStore.instance,
        builder: (context, _) {
          final s = MealStore.instance;
          return Stack(
            children: [
              const Positioned(right: -90, top: 380, child: GlowOrb(size: 340, color: kGreen)),
              const Positioned(left: -110, top: 820, child: GlowOrb(size: 360, color: kOrange)),
              CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _hero(context, s)),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 130),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        _hubCard(),
                        const SizedBox(height: 12),
                        _planAndGymRow(),
                        const SizedBox(height: 12),
                        _fuelCard(s),
                        const SizedBox(height: 22),
                        _title('Health snapshot', 'Based on your profile'),
                        const SizedBox(height: 12),
                        _bmiCard(s.profile),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _tile(Icons.star_rounded, 'Avg meal score',
                                  '${s.avgScore.toStringAsFixed(1)}/10', 'All logged meals', kOrange),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _tile(Icons.local_fire_department_rounded, 'Streak',
                                  '${s.profile.streak} days', 'Keep it going', Colors.deepOrangeAccent),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _title('Health insights', 'What your recent meals say'),
                        const SizedBox(height: 12),
                        _insightsCard(s),
                        const SizedBox(height: 22),
                        _recent(s),
                      ]),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// Two small cards: the AI plan (with the saved body scan) and gyms nearby.
  Widget _planAndGymRow() {
    return AnimatedBuilder(
      animation: FitnessStore.instance,
      builder: (context, _) {
        final f = FitnessStore.instance;
        final scan = f.latestScan;
        final plan = f.plan;
        final planSub = plan != null
            ? '${plan.workoutDays} workouts / week'
            : (scan != null ? 'Body scan saved • create plan' : 'Scan your body first');
        return Column(
          children: [
            _mealScheduleCard(plan),
            const SizedBox(height: 12),
            IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _miniCard(
                  icon: Icons.auto_awesome_rounded,
                  color: kGreen,
                  title: 'My AI Plan',
                  sub: planSub,
                  badge: plan != null && (plan.remindWorkouts || plan.remindMeals)
                      ? Icons.notifications_active_rounded
                      : null,
                  onTap: () => Get.to(() => const PlanScreen()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _miniCard(
                  icon: Icons.location_on_rounded,
                  color: _blue,
                  title: 'Gyms near me',
                  sub: 'Find & get directions',
                  onTap: () => Get.to(() => const GymsScreen()),
                ),
              ),
            ],
          ),
        ),
          ],
        );
      },
    );
  }

  /// Big card: today's next meal from the AI meal schedule.
  Widget _mealScheduleCard(FitnessPlan? plan) {
    return AnimatedBuilder(
      animation: MealLog.instance,
      builder: (context, _) {
        final now = DateTime.now();
        final today = dayOnly(now);
        String title = 'Meal schedule';
        String sub = 'AI nutritionist: what to eat and when';
        var done = 0, total = 0;
        if (plan != null) {
          final menu = plan.mealsFor(now.weekday);
          total = menu.length;
          String? next;
          for (var i = 0; i < menu.length; i++) {
            final s = MealLog.instance.state(today, i, menu[i], now);
            if (s == SlotState.eaten || s == SlotState.other) done++;
            if (next == null && (s == SlotState.dueNow || s == SlotState.upcoming)) {
              next = '${menu[i].label} at ${menu[i].time} • ${menu[i].idea}';
            }
          }
          sub = next ?? 'All meals done for today 🎉';
          title = 'Today\'s meals  $done/$total';
        }
        return GlassCard(
          onTap: () => Get.to(() => const MealScheduleScreen()),
          tint: kOrange,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(color: kOrange.withOpacity(0.18), shape: BoxShape.circle),
                child: const Icon(Icons.restaurant_menu_rounded, color: kOrange, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 12.5, height: 1.3)),
                  ],
                ),
              ),
              const Icon(Icons.calendar_month_rounded, color: Colors.white54),
            ],
          ),
        );
      },
    );
  }

  Widget _miniCard({
    required IconData icon,
    required Color color,
    required String title,
    required String sub,
    required VoidCallback onTap,
    IconData? badge,
  }) {
    return GlassCard(
      onTap: onTap,
      tint: color,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const Spacer(),
              if (badge != null) Icon(badge, color: color, size: 16),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _hubCard() {
    return GlassCard(
      onTap: () => Get.to(() => const HubView()),
      tint: kGreen,
      padding: const EdgeInsets.all(16),
      child: const Row(
        children: [
          Icon(Icons.groups_rounded, color: kGreen, size: 28),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Fitness Hub',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text('Challenges, announcements and workout schedule',
                    style: TextStyle(color: Colors.white60, fontSize: 12.5)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.white54),
        ],
      ),
    );
  }

  // ======================= HERO =======================

  static const _heroBg = 'assets/images/profile_bg.jpg';

  Widget _hero(BuildContext context, MealStore s) {
    final top = MediaQuery.of(context).padding.top;
    final p = s.profile;

    return Column(
      children: [
        SizedBox(
          height: top + 262,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Food photo background
              Positioned.fill(
                child: Image.asset(_heroBg, fit: BoxFit.cover, alignment: Alignment.center),
              ),
              // Darken the top for the buttons, fade the bottom into the app background.
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.55),
                        Colors.black.withOpacity(0.10),
                        kBg.withOpacity(0.85),
                        kBg,
                      ],
                      stops: const [0, 0.35, 0.82, 1],
                    ),
                  ),
                ),
              ),

              // Top bar
              Positioned(
                left: 16,
                right: 16,
                top: top + 8,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _circleBtn(Icons.logout_rounded, () => _confirmLogout(context)),
                    const Text('Profile',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    _circleBtn(Icons.edit_rounded, () => _editProfile(context)),
                  ],
                ),
              ),

              // Avatar (tap to change)
              Positioned(
                left: 0,
                right: 0,
                top: top + 96,
                child: Center(child: _avatar(context, p)),
              ),
            ],
          ),
        ),

        // Name + stats
        Text(p.name,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
        if (p.email.isNotEmpty)
          Text(p.email, style: const TextStyle(fontSize: 12.5, color: Colors.white38)),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _stat('${p.streak}', 'Day streak'),
            _vDivider(),
            _stat('${s.meals.length}', 'Meals logged'),
            _vDivider(),
            _stat(s.avgScore.toStringAsFixed(1), 'Avg score'),
          ],
        ),
        const SizedBox(height: 8),
        Text('${p.goal}  |  ${p.targetKcal} kcal per day',
            style: const TextStyle(fontSize: 13, color: Colors.white54)),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip('BMI ${p.bmi.toStringAsFixed(1)}', Icons.monitor_heart_rounded, p.bmiColor),
              _chip('${p.weightKg.toStringAsFixed(0)} kg', Icons.monitor_weight_outlined, _purple),
              _chip('${p.heightCm.toStringAsFixed(0)} cm', Icons.height_rounded, _blue),
              _chip('Age ${p.age}', Icons.cake_outlined, kOrange),
              _chip(p.goal, Icons.flag_rounded, kGreen),
            ],
          ),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1E1C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Log out?', style: TextStyle(fontWeight: FontWeight.w900)),
        content: const Text('Your meals and profile stay saved in your account.',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              AuthService.signOut();
            },
            child: const Text('Log out',
                style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _avatar(BuildContext context, UserProfile p) {
    return GestureDetector(
      onTap: () => _changePhoto(context),
      child: SizedBox(
        width: 150,
        height: 150,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1B1E1C),
                border: Border.all(color: Colors.white, width: 4),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
                image: p.avatarImage == null
                    ? null
                    : DecorationImage(image: p.avatarImage!, fit: BoxFit.cover),
              ),
              child: p.avatarImage == null
                  ? const Icon(Icons.person_rounded, size: 70, color: Colors.white54)
                  : null,
            ),
            Positioned(
              right: 2,
              bottom: 6,
              child: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: kGreen,
                  shape: BoxShape.circle,
                  border: Border.all(color: kBg, width: 3),
                ),
                child: const Icon(Icons.camera_alt_rounded, size: 18, color: Colors.black),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Change profile photo ----

  void _changePhoto(BuildContext context) {
    final store = MealStore.instance;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1E1C),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('Change profile photo',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(height: 8),
              _photoOption(Icons.photo_camera_rounded, 'Take a photo', () {
                Navigator.pop(ctx);
                _pickAvatar(context, ImageSource.camera);
              }),
              _photoOption(Icons.photo_library_rounded, 'Choose from gallery', () {
                Navigator.pop(ctx);
                _pickAvatar(context, ImageSource.gallery);
              }),
              if (store.profile.avatarBytes != null)
                _photoOption(Icons.delete_outline_rounded, 'Remove photo', () {
                  Navigator.pop(ctx);
                  store.setAvatar(null);
                }, color: Colors.redAccent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoOption(IconData icon, String label, VoidCallback onTap,
      {Color color = Colors.white}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
    );
  }

  Future<void> _pickAvatar(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 900,
        imageQuality: 85,
      );
      if (file == null) return;
      MealStore.instance.setAvatar(await file.readAsBytes());
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          content: Text('Could not update your photo: $e'),
        ),
      );
    }
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap) {
    return GlassCard(
      onTap: onTap,
      radius: 22,
      blur: 12,
      padding: const EdgeInsets.all(10),
      child: Icon(icon, size: 18, color: Colors.white),
    );
  }

  Widget _stat(String value, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white54)),
        ],
      ),
    );
  }

  Widget _vDivider() => Container(width: 1, height: 26, color: Colors.white12);

  Widget _chip(String text, IconData icon, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: c.withOpacity(0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.withOpacity(0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: c),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c)),
        ],
      ),
    );
  }

  // ======================= SECTIONS =======================

  Widget _title(String t, String sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 2),
        Text(sub, style: const TextStyle(fontSize: 12, color: Colors.white38)),
      ],
    );
  }

  double _frac(double v, double goal) =>
      goal <= 0 ? 0 : (v / goal).clamp(0.0, 1.0).toDouble();

  Widget _fuelCard(MealStore s) {
    final t = s.profile.targetKcal;
    final cal = s.todayCalories;
    final over = cal > t;
    final c = over ? Colors.orangeAccent : kGreen;

    return GlassCard(
      child: Row(
        children: [
          CalorieRing(
            size: 134,
            stroke: 13,
            value: cal.toDouble(),
            max: t.toDouble(),
            color: c,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$cal', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
                Text('of $t kcal',
                    style: const TextStyle(fontSize: 11, color: Colors.white54)),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Today's fuel",
                    style: TextStyle(fontSize: 12, color: Colors.white54)),
                const SizedBox(height: 2),
                Text(
                  over ? '${cal - t} kcal over' : '${t - cal} kcal left',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: c),
                ),
                const SizedBox(height: 14),
                _macroRow('Protein', s.todayProtein, s.proteinGoal, _blue),
                const SizedBox(height: 9),
                _macroRow('Carbs', s.todayCarbs, s.carbsGoal, kOrange),
                const SizedBox(height: 9),
                _macroRow('Fat', s.todayFat, s.fatGoal, _pink),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroRow(String label, double v, double goal, Color color) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
            const Spacer(),
            Text('${v.round()}/${goal.round()} g',
                style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: _frac(v, goal),
            minHeight: 5,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  Widget _bmiCard(UserProfile p) {
    final f = ((p.bmi - 15) / 20).clamp(0.0, 1.0).toDouble();
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('Body mass index',
                  style: TextStyle(fontSize: 13, color: Colors.white70)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: p.bmiColor.withOpacity(0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(p.bmiLabel,
                    style: TextStyle(
                        color: p.bmiColor, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(p.bmi.toStringAsFixed(1),
              style: TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: p.bmiColor)),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) {
              final x = c.maxWidth * f;
              return SizedBox(
                height: 22,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 8,
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          gradient: const LinearGradient(
                            colors: [_blue, kGreen, kGreen, Colors.orangeAccent, Colors.redAccent],
                            stops: [0, 0.175, 0.5, 0.75, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: x - 8,
                      top: 3,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(color: p.bmiColor, width: 3),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.3), blurRadius: 6),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Healthy weight for ${p.heightCm.toStringAsFixed(0)} cm: ${p.healthyMinKg.toStringAsFixed(0)}-${p.healthyMaxKg.toStringAsFixed(0)} kg',
            style: const TextStyle(fontSize: 12, color: Colors.white54),
          ),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, String label, String value, String sub, Color c) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c, size: 22),
          const SizedBox(height: 10),
          Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70)),
          Text(sub, style: const TextStyle(fontSize: 11, color: Colors.white38)),
        ],
      ),
    );
  }

  Widget _insightsCard(MealStore s) {
    final items = s.insights();
    return GlassCard(
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: items[i].color.withOpacity(0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(items[i].icon, size: 18, color: items[i].color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].title,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(items[i].text,
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.white60, height: 1.35)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ======================= RECENT MEALS =======================

  Widget _recent(MealStore s) {
    final meals = s.recent(4);
    if (meals.isEmpty) {
      return GlassCard(
        child: const Center(
          child: Text('No meals yet. Scan your first dish.',
              style: TextStyle(color: Colors.white60)),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Recent meals', 'Your last ${meals.length} scans'),
        const SizedBox(height: 16),
        _tiltedStack(meals),
        const SizedBox(height: 22),
        for (var i = 0; i < meals.length; i++) _timelineRow(meals[i], last: i == meals.length - 1),
      ],
    );
  }

  Widget _tiltedStack(List<Meal> meals) {
    return SizedBox(
      height: 215,
      child: LayoutBuilder(
        builder: (context, c) {
          final w = c.maxWidth;
          final sideW = w * 0.40;
          final midW = w * 0.44;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              if (meals.length > 1)
                Positioned(left: 2, top: 28, child: _tiltCard(meals[1], sideW, 170, -0.1)),
              if (meals.length > 2)
                Positioned(right: 2, top: 28, child: _tiltCard(meals[2], sideW, 170, 0.1)),
              Positioned(
                left: (w - midW) / 2,
                top: 0,
                child: _tiltCard(meals[0], midW, 205, 0),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tiltCard(Meal m, double w, double h, double angle) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: Stack(
            fit: StackFit.expand,
            children: [
              MealImage(m),
              Positioned(
                left: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('${m.calories} kcal',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timelineRow(Meal m, {required bool last}) {
    final c = verdictColor(m.verdict);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (!last)
          Positioned(
            left: 5,
            top: 40,
            bottom: -34,
            child: Container(width: 2, color: Colors.white12),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 34),
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c,
                  boxShadow: [BoxShadow(color: c.withOpacity(0.6), blurRadius: 8)],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  radius: 24,
                  blur: 16,
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(width: 62, height: 62, child: MealImage(m)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 3),
                            Text(_ago(m.time),
                                style: const TextStyle(fontSize: 11, color: Colors.white54)),
                            const SizedBox(height: 3),
                            Text(
                              'P ${m.protein.round()}g   C ${m.carbs.round()}g   F ${m.fat.round()}g',
                              style: const TextStyle(fontSize: 11, color: Colors.white38),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${m.calories}',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w900)),
                          const Text('kcal',
                              style: TextStyle(fontSize: 10, color: Colors.white38)),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.withOpacity(0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(m.verdict,
                                style: TextStyle(
                                    color: c, fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    if (d.inHours < 24) return '${d.inHours} h ago';
    return '${d.inDays} d ago';
  }

  // ======================= EDIT PROFILE =======================

  void _editProfile(BuildContext context) {
    final store = MealStore.instance;
    final p = store.profile;
    final name = TextEditingController(text: p.name);
    final age = TextEditingController(text: '${p.age}');
    final height = TextEditingController(text: p.heightCm.toStringAsFixed(0));
    final weight = TextEditingController(text: p.weightKg.toStringAsFixed(0));
    final target = TextEditingController(text: '${p.targetKcal}');
    var gender = p.gender;
    var goal = p.goal;
    var activity = p.activity;

    InputDecoration deco(String label) => InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: Colors.white.withOpacity(0.06),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        );

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(t, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        );

    Widget chips(List<String> options, String selected, void Function(String) onPick) {
      return Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final o in options)
            ChoiceChip(
              label: Text(o),
              selected: selected == o,
              selectedColor: kGreen.withOpacity(0.3),
              backgroundColor: Colors.white.withOpacity(0.06),
              labelStyle: TextStyle(
                  color: selected == o ? kGreen : Colors.white70, fontWeight: FontWeight.w700),
              onSelected: (_) => onPick(o),
            ),
        ],
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            decoration: const BoxDecoration(
              color: Color(0xFF1B1E1C),
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Edit profile',
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 16),
                    TextField(controller: name, decoration: deco('Name')),
                    label('Gender'),
                    chips(const ['Male', 'Female'], gender, (v) => setSheet(() => gender = v)),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                              controller: age,
                              keyboardType: TextInputType.number,
                              decoration: deco('Age')),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                              controller: height,
                              keyboardType: TextInputType.number,
                              decoration: deco('Height (cm)')),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                              controller: weight,
                              keyboardType: TextInputType.number,
                              decoration: deco('Weight (kg)')),
                        ),
                      ],
                    ),
                    label('Goal'),
                    chips(UserProfile.goals, goal, (v) => setSheet(() => goal = v)),
                    label('Activity level'),
                    chips(UserProfile.activities.keys.toList(), activity,
                        (v) => setSheet(() => activity = v)),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: TextField(
                              controller: target,
                              keyboardType: TextInputType.number,
                              decoration: deco('Daily calories (kcal)')),
                        ),
                        const SizedBox(width: 10),
                        TextButton(
                          onPressed: () {
                            final kcal = UserProfile.calcKcal(
                              gender: gender,
                              age: int.tryParse(age.text) ?? p.age,
                              heightCm: double.tryParse(height.text) ?? p.heightCm,
                              weightKg: double.tryParse(weight.text) ?? p.weightKg,
                              goal: goal,
                              activity: activity,
                            );
                            setSheet(() => target.text = '$kcal');
                          },
                          child: const Text('Auto-\ncalculate',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: kGreen, fontWeight: FontWeight.w800, fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kGreen,
                          foregroundColor: Colors.black,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                        ),
                        onPressed: () {
                          final h = double.tryParse(height.text);
                          final w = double.tryParse(weight.text);
                          final a = int.tryParse(age.text);
                          final k = int.tryParse(target.text);
                          store.updateProfile((p) {
                            if (name.text.trim().isNotEmpty) p.name = name.text.trim();
                            if (a != null && a > 0 && a < 120) p.age = a;
                            if (h != null && h >= 80 && h <= 250) p.heightCm = h;
                            if (w != null && w >= 20 && w <= 300) p.weightKg = w;
                            if (k != null && k >= 800 && k <= 6000) p.targetKcal = k;
                            p.gender = gender;
                            p.goal = goal;
                            p.activity = activity;
                          });
                          Navigator.pop(ctx);
                        },
                        child: const Text('Save changes',
                            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
