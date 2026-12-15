import 'package:flutter/material.dart';
import '../services/fitness_store.dart';
import '../services/plan_service.dart';
import '../widgets/glass_widgets.dart';
import '../services/video_links.dart';
import 'gyms_screen.dart';
import 'meal_schedule_screen.dart';

const _red = Color(0xFFFF6B6B);
const _blue = Color(0xFF64B5F6);

/// The AI fitness plan: what to eat, what to avoid, which exercises,
/// the weekly schedule and reminder settings.
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  final _store = FitnessStore.instance;
  int? _openDay = DateTime.now().weekday - 1; // today's card starts open
  String? _error;
  bool _savingReminders = false;

  Future<void> _generate() async {
    setState(() => _error = null);
    try {
      await _store.generatePlan();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _confirmRegenerate() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1B1E1C),
        title: const Text('Make a new plan?'),
        content: const Text(
            'The AI will build a fresh plan from your profile and latest saved body scan. '
            'Your reminder settings stay the same.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('New plan', style: TextStyle(color: kGreen))),
        ],
      ),
    );
    if (ok == true) _generate();
  }

  Future<void> _reminders({bool? workouts, bool? meals, String? time}) async {
    setState(() => _savingReminders = true);
    try {
      final n = await _store.setReminders(workouts: workouts, meals: meals, workoutTime: time);
      if (!mounted) return;
      final msg = n < 0
          ? 'Notifications are blocked. Allow them for Fitai in your phone settings.'
          : (n == 0 ? 'Reminders are off.' : '$n reminders set on this phone.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: n < 0 ? Colors.redAccent : const Color(0xFF384E33),
        content: Text(msg),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.redAccent,
          content: Text('Could not set reminders: $e'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingReminders = false);
    }
  }

  Future<void> _pickTime(FitnessPlan p) async {
    final (h, m) = parseTime(p.workoutTime);
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h, minute: m));
    if (t == null) return;
    _reminders(time: formatTime(t.hour, t.minute));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        title: const Text('My AI Plan', style: TextStyle(fontWeight: FontWeight.w900)),
        actions: [
          AnimatedBuilder(
            animation: _store,
            builder: (context, _) => _store.plan == null || _store.generating
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Make a new plan',
                    onPressed: _confirmRegenerate,
                    icon: const Icon(Icons.autorenew_rounded),
                  ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          final plan = _store.plan;
          return Stack(
            children: [
              const Positioned(right: -110, top: 40, child: GlowOrb(size: 320, color: kGreen)),
              ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
                children: [
                  if (!_store.planLoaded)
                    const Padding(
                      padding: EdgeInsets.only(top: 120),
                      child: Center(child: CircularProgressIndicator(color: kGreen)),
                    )
                  else if (_store.generating)
                    _generatingCard()
                  else if (plan == null)
                    _emptyCard()
                  else
                    ..._planView(plan),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    GlassCard(
                      tint: Colors.redAccent,
                      child: Text(_error!, style: const TextStyle(color: Colors.white70)),
                    ),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // ======================= EMPTY / LOADING =======================

  Widget _scanStatus() {
    final s = _store.latestScan;
    return Row(
      children: [
        Icon(s == null ? Icons.info_outline_rounded : Icons.check_circle_rounded,
            size: 18, color: s == null ? kOrange : kGreen),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            s == null
                ? 'No body scan saved. Scan and save your body in the Body tab for a more personal plan.'
                : 'Using your body scan from ${_date(s.time)}'
                    '${s.report.buildType.isNotEmpty ? ' (${s.report.buildType})' : ''}.',
            style: const TextStyle(color: Colors.white60, fontSize: 12.5, height: 1.35),
          ),
        ),
      ],
    );
  }

  Widget _emptyCard() {
    return GlassCard(
      tint: kGreen,
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.auto_awesome_rounded, color: kGreen, size: 34),
          const SizedBox(height: 12),
          const Text('Your personal plan',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          const Text(
            'The AI looks at your profile, saved body scan and meals, then tells you what to eat, '
            'what to avoid, which exercises suit your body and builds a weekly schedule with reminders.',
            style: TextStyle(color: Colors.white70, height: 1.45),
          ),
          const SizedBox(height: 14),
          _scanStatus(),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              style: _btn(),
              onPressed: _generate,
              icon: const Icon(Icons.auto_awesome_rounded, size: 20),
              label: const Text('Create my AI plan',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _generatingCard() {
    return const GlassCard(
      padding: EdgeInsets.all(26),
      child: Column(
        children: [
          SizedBox(height: 6),
          CircularProgressIndicator(color: kGreen),
          SizedBox(height: 18),
          Text('Building your plan…', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          SizedBox(height: 6),
          Text('Diet, exercises and a weekly schedule. This can take up to a minute.',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, height: 1.4)),
        ],
      ),
    );
  }

  // ======================= PLAN =======================

  List<Widget> _planView(FitnessPlan p) {
    return [
      _summaryCard(p),
      const SizedBox(height: 12),
      _reminderCard(p),
      const SizedBox(height: 22),
      _title('This week', '${p.workoutDays} workout days'),
      const SizedBox(height: 10),
      ...p.week.asMap().entries.map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _dayCard(e.key, e.value),
          )),
      const SizedBox(height: 12),
      _title('Food', 'What to eat and what to cut down'),
      const SizedBox(height: 10),
      if (p.eat.isNotEmpty) _itemsCard('Eat more', Icons.check_circle_rounded, kGreen, p.eat),
      if (p.limit.isNotEmpty) ...[
        const SizedBox(height: 10),
        _itemsCard('Cut down', Icons.remove_circle_rounded, _red, p.limit),
      ],
      if (p.meals.isNotEmpty) ...[
        const SizedBox(height: 10),
        _mealsCard(p.meals),
      ],
      const SizedBox(height: 22),
      _title('Exercise', 'What suits your body right now'),
      const SizedBox(height: 10),
      if (p.doExercises.isNotEmpty)
        _itemsCard('Do these', Icons.fitness_center_rounded, kGreen, p.doExercises),
      if (p.avoidExercises.isNotEmpty) ...[
        const SizedBox(height: 10),
        _itemsCard('Avoid for now', Icons.block_rounded, _red, p.avoidExercises),
      ],
      const SizedBox(height: 10),
      _gymCard(),
      if (p.tips.isNotEmpty) ...[
        const SizedBox(height: 22),
        _title('Tips', 'Small habits that make it work'),
        const SizedBox(height: 10),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final t in p.tips)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_rounded, size: 18, color: kOrange),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text(t,
                              style: const TextStyle(color: Colors.white70, height: 1.35))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 18),
      Text(
        'Made ${_date(p.createdAt)}. AI guidance only, not medical advice. '
        'Stop any exercise that causes pain.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white30, fontSize: 11, height: 1.4),
      ),
    ];
  }

  Widget _summaryCard(FitnessPlan p) {
    return GlassCard(
      tint: kGreen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(p.summary, style: const TextStyle(fontSize: 15, height: 1.45, color: Colors.white)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (p.calories > 0) _pill('${p.calories} kcal', Icons.local_fire_department_rounded, kOrange),
              if (p.protein > 0) _pill('P ${p.protein} g', Icons.egg_alt_rounded, _blue),
              if (p.carbs > 0) _pill('C ${p.carbs} g', Icons.grain_rounded, kGreen),
              if (p.fat > 0) _pill('F ${p.fat} g', Icons.water_drop_rounded, const Color(0xFFE57AB8)),
              if (p.water > 0) _pill('${p.water.toStringAsFixed(1)} L water', Icons.local_drink_rounded, _blue),
            ],
          ),
          const SizedBox(height: 14),
          _scanStatus(),
        ],
      ),
    );
  }

  Widget _reminderCard(FitnessPlan p) {
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notifications_active_rounded, color: kGreen, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text('Reminders', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              ),
              if (_savingReminders)
                const Padding(
                  padding: EdgeInsets.only(right: 12),
                  child: SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: kGreen)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          _switchRow(
            'Workout alerts',
            'Start time, then each exercise as it comes up',
            p.remindWorkouts,
            (v) => _reminders(workouts: v),
          ),
          if (p.remindWorkouts)
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 6),
              child: GestureDetector(
                onTap: _savingReminders ? null : () => _pickTime(p),
                child: Row(
                  children: [
                    const Icon(Icons.schedule_rounded, size: 18, color: Colors.white54),
                    const SizedBox(width: 8),
                    Text('Workouts start at ${_nice(p.workoutTime)}',
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(width: 6),
                    const Text('Change', style: TextStyle(color: kGreen, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          _switchRow(
            'Meal alerts',
            p.meals.isEmpty
                ? 'Meal times from your plan'
                : p.meals.map((m) => '${m.label} ${_nice(m.time)}').join(' • '),
            p.remindMeals,
            (v) => _reminders(meals: v),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(String title, String sub, bool value, ValueChanged<bool> onChanged) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12, height: 1.3)),
            ],
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: Colors.black,
          activeTrackColor: kGreen,
          onChanged: _savingReminders ? null : onChanged,
        ),
      ],
    );
  }

  Widget _dayCard(int index, PlanDay d) {
    final today = DateTime.now().weekday - 1 == index;
    final open = _openDay == index;
    return GlassCard(
      onTap: d.rest ? null : () => setState(() => _openDay = open ? null : index),
      tint: today ? kGreen : Colors.white,
      opacity: today ? 0.14 : 0.08,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: d.rest ? Colors.white10 : kGreen.withOpacity(0.18),
                ),
                child: Text(d.day.substring(0, 3),
                    style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        color: d.rest ? Colors.white54 : kGreen)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(today ? '${d.day} • Today' : d.day,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      d.rest
                          ? (d.focus.isEmpty ? 'Rest day' : d.focus)
                          : '${d.focus} • ${d.exercises.length} exercises • ~${d.minutes} min',
                      style: const TextStyle(color: Colors.white54, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (!d.rest)
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    color: Colors.white54),
            ],
          ),
          if (open && !d.rest) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < d.exercises.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white12),
                      child: Text('${i + 1}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${d.exercises[i].name}  ${d.exercises[i].sets}',
                              style: const TextStyle(fontWeight: FontWeight.w800)),
                          if (d.exercises[i].how.isNotEmpty)
                            Text(d.exercises[i].how,
                                style: const TextStyle(
                                    color: Colors.white54, fontSize: 12.5, height: 1.3)),
                        ],
                      ),
                    ),
                    Text('${d.exercises[i].minutes} min',
                        style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => openExerciseVideo(d.exercises[i].name),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF0033),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _itemsCard(String title, IconData icon, Color color, List<PlanItem> items) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 12),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: const TextStyle(fontSize: 13.5, height: 1.35, color: Colors.white70),
                      children: [
                        TextSpan(
                            text: items[i].item,
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                        if (items[i].why.isNotEmpty) TextSpan(text: ' – ${items[i].why}'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _mealsCard(List<PlanMeal> meals) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('A day of eating', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const MealScheduleScreen())),
                child: const Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, size: 16, color: kGreen),
                    SizedBox(width: 4),
                    Text('Full week', style: TextStyle(color: kGreen, fontWeight: FontWeight.w800, fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final m in meals)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 64,
                    child: Text(_nice(m.time),
                        style: const TextStyle(color: kOrange, fontWeight: FontWeight.w800, fontSize: 13)),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.label, style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(m.idea,
                            style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _gymCard() {
    return GlassCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GymsScreen())),
      tint: _blue,
      padding: const EdgeInsets.all(16),
      child: const Row(
        children: [
          Icon(Icons.location_on_rounded, color: _blue, size: 26),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Find a gym near you', style: TextStyle(fontWeight: FontWeight.w900)),
                SizedBox(height: 2),
                Text('Gyms around your location, with directions',
                    style: TextStyle(color: Colors.white60, fontSize: 12.5)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.white54),
        ],
      ),
    );
  }

  // ======================= SMALL PARTS =======================

  Widget _title(String t, String sub) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 12.5)),
            ),
          ),
        ],
      );

  Widget _pill(String text, IconData icon, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: c.withOpacity(0.14),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.withOpacity(0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: c),
            const SizedBox(width: 5),
            Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: c)),
          ],
        ),
      );

  ButtonStyle _btn() => ElevatedButton.styleFrom(
        backgroundColor: kGreen,
        foregroundColor: Colors.black,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      );

  String _nice(String hhmm) {
    final (h, m) = parseTime(hhmm);
    final ampm = h < 12 ? 'AM' : 'PM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $ampm';
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  String _date(DateTime d) => '${d.day} ${_months[d.month - 1]}';
}
