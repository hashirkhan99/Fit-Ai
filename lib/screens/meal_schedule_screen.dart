import 'package:flutter/material.dart';
import '../services/fitness_store.dart';
import '../services/meal_log.dart';
import '../services/meal_store.dart';
import '../services/plan_service.dart';
import '../widgets/glass_widgets.dart';

const _blue = Color(0xFF64B5F6);
const _pink = Color(0xFFE57AB8);
const _red = Color(0xFFFF6B6B);
const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// The AI nutritionist: a week calendar, what to eat at what time each day,
/// "I ate it / something else / skip" logging and meal reminders.
class MealScheduleScreen extends StatefulWidget {
  const MealScheduleScreen({super.key});

  @override
  State<MealScheduleScreen> createState() => _MealScheduleScreenState();
}

class _MealScheduleScreenState extends State<MealScheduleScreen> {
  final _store = FitnessStore.instance;
  final _log = MealLog.instance;
  final _meals = MealStore.instance;
  late DateTime _day = dayOnly(DateTime.now());
  int _busySlot = -1;
  String? _error;

  @override
  void initState() {
    super.initState();
    _store.refreshReminders();
  }

  DateTime get _today => dayOnly(DateTime.now());
  DateTime get _weekStart => _day.subtract(Duration(days: _day.weekday - 1));

  void _snack(String text, {bool bad = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: bad ? Colors.redAccent : const Color(0xFF384E33),
      content: Text(text),
    ));
  }

  String _err(Object e) => e.toString().replaceFirst('Exception: ', '');

  // ======================= ACTIONS =======================

  Future<void> _ate(int slot, PlanMeal meal, FitnessPlan plan) async {
    setState(() => _busySlot = slot);
    try {
      await _log.ateAsPlanned(_day, slot, meal, plan);
      if (mounted) _snack('${meal.label} logged • ${meal.kcal} kcal');
    } catch (e) {
      if (mounted) _snack('Could not log it: ${_err(e)}', bad: true);
    } finally {
      if (mounted) setState(() => _busySlot = -1);
    }
  }

  Future<void> _skip(int slot) async {
    try {
      await _log.skip(_day, slot);
    } catch (e) {
      if (mounted) _snack('Could not save: ${_err(e)}', bad: true);
    }
  }

  Future<void> _undo(int slot) async {
    try {
      await _log.undo(_day, slot);
    } catch (e) {
      if (mounted) _snack('Could not undo: ${_err(e)}', bad: true);
    }
  }

  /// Bottom sheet: type what you ate, the AI estimates calories.
  Future<void> _ateOther({int? slot, PlanMeal? meal}) async {
    final ctrl = TextEditingController();
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
          decoration: const BoxDecoration(
            color: Color(0xFF1B1E1C),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration:
                        BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(meal != null ? 'What did you have for ${meal.label.toLowerCase()}?' : 'Log extra food',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                const Text('Write it in any language. The AI estimates calories and macros.',
                    style: TextStyle(color: Colors.white60, fontSize: 12.5)),
                const SizedBox(height: 14),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 3,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (v) => Navigator.pop(ctx, v),
                  decoration: InputDecoration(
                    hintText: 'e.g. 2 roti, chicken karahi, 1 glass lassi',
                    hintStyle: const TextStyle(color: Colors.white30),
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.06),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kGreen,
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
                    ),
                    onPressed: () => Navigator.pop(ctx, ctrl.text),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                    label: const Text('Log it', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    setState(() => _busySlot = slot ?? 99);
    try {
      final m = await _log.ateSomethingElse(_day, slot, text.trim(), meal: meal);
      if (mounted) _snack('${m.name} • ${m.calories} kcal added');
    } catch (e) {
      if (mounted) _snack(_err(e), bad: true);
    } finally {
      if (mounted) setState(() => _busySlot = -1);
    }
  }

  Future<void> _toggleReminders(bool on) async {
    try {
      final n = await _store.setReminders(meals: on);
      if (!mounted) return;
      if (n < 0) {
        _snack('Notifications are blocked. Allow them for Fitai in phone settings.', bad: true);
      } else {
        _snack(on ? 'Meal reminders on 🔔' : 'Meal reminders off');
      }
    } catch (e) {
      if (mounted) _snack('Could not change reminders: ${_err(e)}', bad: true);
    }
  }

  Future<void> _generate() async {
    setState(() => _error = null);
    try {
      await _store.generatePlan();
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  // ======================= BUILD =======================

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: kBg,
      body: Stack(
        children: [
          const Positioned(left: -140, top: -80, child: GlowOrb(size: 380, color: Color(0xFF2E7D32))),
          const Positioned(right: -160, top: 380, child: GlowOrb(size: 380, color: kOrange)),
          AnimatedBuilder(
            animation: Listenable.merge([_store, _log, _meals]),
            builder: (context, _) {
              final plan = _store.plan;
              return ListView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, top + 10, 16, 40),
                children: [
                  _header(plan),
                  const SizedBox(height: 16),
                  if (!_store.planLoaded)
                    const Padding(
                      padding: EdgeInsets.only(top: 80),
                      child: Center(child: CircularProgressIndicator(color: kGreen)),
                    )
                  else if (plan == null)
                    _noPlan()
                  else
                    ..._content(plan),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _header(FitnessPlan? plan) {
    return Row(
      children: [
        GlassCard(
          onTap: () => Navigator.of(context).maybePop(),
          radius: 24,
          blur: 14,
          padding: const EdgeInsets.all(13),
          child: const Icon(Icons.arrow_back_rounded, size: 22),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Meal schedule', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              Text('Your AI nutritionist', style: TextStyle(fontSize: 12, color: Colors.white54)),
            ],
          ),
        ),
        if (plan != null)
          GlassCard(
            onTap: () => _toggleReminders(!plan.remindMeals),
            radius: 24,
            blur: 14,
            tint: plan.remindMeals ? kGreen : Colors.white,
            opacity: plan.remindMeals ? 0.2 : 0.08,
            padding: const EdgeInsets.all(13),
            child: Icon(
              plan.remindMeals ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
              size: 22,
              color: plan.remindMeals ? kGreen : Colors.white70,
            ),
          ),
      ],
    );
  }

  Widget _noPlan() {
    final gen = _store.generating;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.restaurant_menu_rounded, color: kGreen, size: 34),
          const SizedBox(height: 12),
          const Text('No meal plan yet',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          const Text(
            'The AI nutritionist builds a 7-day menu from your profile, body scan and the food you log: '
            'what to eat, at what time, and how much.',
            style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 13),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 12.5)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kGreen,
                foregroundColor: Colors.black,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
              onPressed: gen ? null : _generate,
              icon: gen
                  ? const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(gen ? 'Building your plan (about 1 min)...' : 'Create my AI meal plan',
                  style: const TextStyle(fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _content(FitnessPlan plan) {
    final menu = plan.mealsFor(_day.weekday);
    return [
      _weekStrip(plan),
      const SizedBox(height: 14),
      _daySummary(plan, menu),
      if (_day == _today) ...[
        const SizedBox(height: 12),
        _coachBanner(menu),
      ],
      const SizedBox(height: 18),
      Row(
        children: [
          Text(_day == _today ? "Today's menu" : '${_weekdayShort[_day.weekday - 1]}, ${_day.day} ${_monthShort[_day.month - 1]}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          const Spacer(),
          Text('${plan.calories} kcal plan',
              style: const TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w700)),
        ],
      ),
      const SizedBox(height: 12),
      if (menu.isEmpty)
        GlassCard(
          child: const Text('This plan has no meals. Make a new plan from My AI Plan.',
              style: TextStyle(color: Colors.white70)),
        )
      else
        for (var i = 0; i < menu.length; i++) _slot(i, menu[i], plan, last: i == menu.length - 1),
      const SizedBox(height: 6),
      _extraFood(),
      const SizedBox(height: 18),
      _nutritionistCard(plan),
      if (!plan.hasWeekMenu) ...[
        const SizedBox(height: 12),
        GlassCard(
          tint: kOrange,
          opacity: 0.08,
          onTap: _store.generating ? null : _generate,
          child: Row(
            children: [
              const Icon(Icons.autorenew_rounded, color: kOrange),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _store.generating
                      ? 'Building a new plan...'
                      : 'Your plan repeats one menu every day. Tap to get a new plan with a different menu for each day.',
                  style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  // ======================= WEEK STRIP =======================

  Widget _weekStrip(FitnessPlan plan) {
    final start = _weekStart;
    return GlassCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _day = _day.subtract(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_left_rounded, color: Colors.white70),
              ),
              Expanded(
                child: Text(
                  '${start.day} ${_monthShort[start.month - 1]} – '
                  '${start.add(const Duration(days: 6)).day} ${_monthShort[start.add(const Duration(days: 6)).month - 1]}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(() => _day = _day.add(const Duration(days: 7))),
                icon: const Icon(Icons.chevron_right_rounded, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 7; i++) Expanded(child: _dayChip(start.add(Duration(days: i)), plan)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dayChip(DateTime d, FitnessPlan plan) {
    final selected = d == _day;
    final isToday = d == _today;
    final menu = plan.mealsFor(d.weekday);
    var done = 0;
    for (var i = 0; i < menu.length; i++) {
      final s = _log.state(d, i, menu[i]);
      if (s == SlotState.eaten || s == SlotState.other) done++;
    }
    final frac = menu.isEmpty ? 0.0 : done / menu.length;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _day = d),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? kGreen : Colors.white.withOpacity(isToday ? 0.10 : 0.0),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          children: [
            Text(_weekdayShort[d.weekday - 1].substring(0, 2),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.black54 : Colors.white54)),
            const SizedBox(height: 4),
            Text('${d.day}',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w900, color: selected ? Colors.black : Colors.white)),
            const SizedBox(height: 6),
            SizedBox(
              width: 22,
              height: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: frac,
                  backgroundColor: selected ? Colors.black12 : Colors.white12,
                  valueColor: AlwaysStoppedAnimation(selected ? Colors.black : kGreen),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================= DAY SUMMARY =======================

  List<Meal> _diaryFor(DateTime d) =>
      _meals.meals.where((m) => dayOnly(m.time) == d).toList();

  Widget _daySummary(FitnessPlan plan, List<PlanMeal> menu) {
    final diary = _diaryFor(_day);
    final eaten = diary.fold<int>(0, (s, m) => s + m.calories);
    final p = diary.fold<double>(0, (s, m) => s + m.protein);
    final c = diary.fold<double>(0, (s, m) => s + m.carbs);
    final f = diary.fold<double>(0, (s, m) => s + m.fat);
    final target = plan.calories > 0 ? plan.calories : _meals.profile.targetKcal;
    final left = target - eaten;
    return GlassCard(
      child: Row(
        children: [
          CalorieRing(
            size: 112,
            stroke: 11,
            value: eaten.toDouble(),
            max: target.toDouble(),
            color: left < -150 ? _red : kGreen,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$eaten', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
                Text('of $target kcal', style: const TextStyle(fontSize: 10, color: Colors.white54)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  left >= 0 ? '$left kcal left' : '${-left} kcal over',
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w900, color: left >= 0 ? Colors.white : _red),
                ),
                const SizedBox(height: 10),
                _macro('Protein', p, plan.protein, _blue),
                const SizedBox(height: 7),
                _macro('Carbs', c, plan.carbs, kOrange),
                const SizedBox(height: 7),
                _macro('Fat', f, plan.fat, _pink),
                if (plan.water > 0) ...[
                  const SizedBox(height: 9),
                  Row(
                    children: [
                      const Icon(Icons.water_drop_rounded, size: 14, color: _blue),
                      const SizedBox(width: 5),
                      Text('Drink ${plan.water.toStringAsFixed(1)} L water',
                          style: const TextStyle(fontSize: 11.5, color: Colors.white60)),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _macro(String label, double got, int goal, Color color) {
    final frac = goal <= 0 ? 0.0 : (got / goal).clamp(0.0, 1.0).toDouble();
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: Colors.white60)),
            const Spacer(),
            Text('${got.round()}/${goal}g',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 5,
            backgroundColor: Colors.white12,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }

  // ======================= COACH BANNER =======================

  String _dur(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    if (h == 0) return '$m min';
    return m == 0 ? '$h h' : '$h h $m min';
  }

  /// The nutritionist's nudge for right now: next meal, a missed meal, or a long gap.
  Widget _coachBanner(List<PlanMeal> menu) {
    final now = DateTime.now();
    IconData icon = Icons.schedule_rounded;
    Color color = kGreen;
    String title;
    String text;

    int? missed, due, next;
    for (var i = 0; i < menu.length; i++) {
      final s = _log.state(_day, i, menu[i], now);
      if (s == SlotState.missed) missed = i;
      if (s == SlotState.dueNow && due == null) due = i;
      if (s == SlotState.upcoming && next == null) next = i;
    }
    DateTime at(PlanMeal m) => DateTime(_day.year, _day.month, _day.day, m.hour, m.minute);

    // Time since anything was last eaten today.
    final todays = _diaryFor(_day)..sort((a, b) => b.time.compareTo(a.time));
    final sinceLast = todays.isEmpty ? null : now.difference(todays.first.time);

    if (due != null) {
      final m = menu[due];
      final late = now.difference(at(m));
      icon = Icons.restaurant_rounded;
      color = kOrange;
      title = late.isNegative ? '${m.label} in ${_dur(-late)}' : '${m.label} time now';
      text = m.idea;
    } else if (missed != null && next == null) {
      final m = menu[missed];
      icon = Icons.warning_amber_rounded;
      color = _red;
      title = '${m.label} not logged';
      text = 'It is ${_dur(now.difference(at(m)))} past ${m.label.toLowerCase()} time. '
          'If you ate, log it. If not, have something light now so you don\'t overeat later.';
    } else if (next != null) {
      final m = menu[next];
      title = 'Next: ${m.label} at ${m.time}';
      text = 'In ${_dur(at(m).difference(now))}. ${m.idea}';
      if (sinceLast != null && sinceLast.inHours >= 5) {
        icon = Icons.hourglass_bottom_rounded;
        color = kOrange;
        text = 'You last ate ${_dur(sinceLast)} ago. A small snack (fruit, nuts, yogurt) keeps your energy up. '
            '${m.label} at ${m.time}.';
      }
    } else {
      icon = Icons.celebration_rounded;
      title = 'All meals done for today';
      text = 'Great job sticking to your plan. Drink some water and sleep well.';
    }

    return GlassCard(
      tint: color,
      opacity: 0.12,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ======================= TIMELINE SLOT =======================

  (Color, String, IconData) _look(SlotState s) {
    switch (s) {
      case SlotState.eaten:
        return (kGreen, 'Eaten', Icons.check_circle_rounded);
      case SlotState.other:
        return (_blue, 'Ate other', Icons.edit_note_rounded);
      case SlotState.skipped:
        return (Colors.white38, 'Skipped', Icons.remove_circle_outline_rounded);
      case SlotState.missed:
        return (_red, 'Missed', Icons.error_outline_rounded);
      case SlotState.dueNow:
        return (kOrange, 'Now', Icons.restaurant_rounded);
      case SlotState.upcoming:
        return (Colors.white54, 'Upcoming', Icons.schedule_rounded);
    }
  }

  Widget _slot(int i, PlanMeal meal, FitnessPlan plan, {required bool last}) {
    final s = _log.state(_day, i, meal);
    final (color, label, icon) = _look(s);
    final log = _log.log(_day, i);
    final logged = log != null;
    final future = _day.isAfter(_today);
    final busy = _busySlot == i;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Time + timeline rail
          SizedBox(
            width: 54,
            child: Column(
              children: [
                const SizedBox(height: 16),
                Text(meal.time, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    boxShadow: [BoxShadow(color: color.withOpacity(0.6), blurRadius: 8)],
                  ),
                ),
                if (!last)
                  Expanded(
                    child: Container(width: 2, margin: const EdgeInsets.only(top: 4), color: Colors.white12),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassCard(
                radius: 24,
                padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                tint: s == SlotState.dueNow ? kOrange : Colors.white,
                opacity: s == SlotState.dueNow ? 0.12 : 0.08,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(meal.label,
                              style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900)),
                        ),
                        if (meal.kcal > 0)
                          Text('${meal.kcal} kcal',
                              style: const TextStyle(fontSize: 11.5, color: Colors.white54, fontWeight: FontWeight.w700)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 12, color: color),
                              const SizedBox(width: 4),
                              Text(label,
                                  style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w800)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(meal.idea, style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4)),
                    if (log != null && log.status == 'other') ...[
                      const SizedBox(height: 6),
                      Text('You had: ${log.note} (${log.kcal} kcal)',
                          style: const TextStyle(fontSize: 12, color: _blue, fontWeight: FontWeight.w700)),
                    ],
                    const SizedBox(height: 10),
                    if (busy)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 6),
                        child: SizedBox(
                            height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: kGreen)),
                      )
                    else if (logged)
                      GestureDetector(
                        onTap: () => _undo(i),
                        child: const Text('Undo',
                            style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w800)),
                      )
                    else if (!future)
                      Row(
                        children: [
                          _action('Ate it', Icons.check_rounded, kGreen, filled: true,
                              onTap: () => _ate(i, meal, plan)),
                          const SizedBox(width: 8),
                          _action('Other', Icons.edit_rounded, _blue,
                              onTap: () => _ateOther(slot: i, meal: meal)),
                          const SizedBox(width: 8),
                          _action('Skip', Icons.close_rounded, Colors.white54, onTap: () => _skip(i)),
                        ],
                      )
                    else
                      const Text('Planned',
                          style: TextStyle(color: Colors.white38, fontSize: 12, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon, Color color,
      {required VoidCallback onTap, bool filled = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: filled ? color : color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(16),
          border: filled ? null : Border.all(color: color.withOpacity(0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: filled ? Colors.black : color),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w900, color: filled ? Colors.black : color)),
          ],
        ),
      ),
    );
  }

  Widget _extraFood() {
    final busy = _busySlot == 99;
    return GlassCard(
      onTap: busy || _day.isAfter(_today) ? null : () => _ateOther(),
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: kGreen))
              : const Icon(Icons.add_circle_outline_rounded, color: kGreen),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Ate something else? Log a snack or extra food',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white38),
        ],
      ),
    );
  }

  // ======================= NUTRITIONIST =======================

  Widget _nutritionistCard(FitnessPlan plan) {
    Widget chips(List<PlanItem> items, Color c) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final it in items.take(8))
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: c.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.withOpacity(0.3)),
                ),
                child: Text(it.item, style: TextStyle(fontSize: 12, color: c, fontWeight: FontWeight.w700)),
              ),
          ],
        );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.health_and_safety_rounded, color: kGreen, size: 20),
              SizedBox(width: 8),
              Text('Nutritionist notes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900)),
            ],
          ),
          if (plan.summary.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(plan.summary, style: const TextStyle(fontSize: 13, color: Colors.white70, height: 1.4)),
          ],
          if (plan.eat.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Eat more', style: TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            chips(plan.eat, kGreen),
          ],
          if (plan.limit.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text('Cut down', style: TextStyle(fontSize: 12, color: Colors.white54, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            chips(plan.limit, _red),
          ],
          if (plan.tips.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final t in plan.tips.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.tips_and_updates_rounded, size: 16, color: kOrange),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(t, style: const TextStyle(fontSize: 12.5, color: Colors.white70, height: 1.35))),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
