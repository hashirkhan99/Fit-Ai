import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'plan_service.dart';

/// Schedules the plan's reminders on this phone:
///   - each workout day: "time to start", then one alert per exercise
///     ("Now: Chair squats 3 x 12"), spaced by how long each one takes
///   - the next 7 days: one alert per planned meal from that day's menu, and a
///     follow-up 90 min later ("Did you eat lunch?") unless it was logged
/// Workout alerts repeat weekly. Meal alerts cover a rolling 7-day window that
/// is refreshed whenever the app opens.
class PlanReminders {
  PlanReminders._();

  static const _channelId = 'fitai_plan';
  static const _channelName = 'Workout & meal reminders';
  // Reminder ids live in their own range so hub alerts are never touched.
  static const _firstId = 5000;
  static const _lastId = 5199;
  // Meals: 5100 + weekday*10 + slot, follow-ups +5 (slot 0-4).
  static const _mealBase = 5100;
  static int _mealId(DateTime day, int slot) => _mealBase + (day.weekday - 1) * 10 + slot;

  /// Called with the payload when a reminder is tapped ("plan" or "meal").
  static void Function(String? payload)? onTap;

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      debugPrint('Timezone lookup failed, using UTC offset: $e');
      final offset = DateTime.now().timeZoneOffset;
      tz.setLocalLocation(tz.Location('Local', [tz.minTime], [0], [
        tz.TimeZone(offset, isDst: false, abbreviation: 'LOC'),
      ]));
    }
    await _plugin.initialize(
      onDidReceiveNotificationResponse: (r) => onTap?.call(r.payload),
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    await _android?.createNotificationChannel(const AndroidNotificationChannel(
      _channelId,
      _channelName,
      description: 'Your AI plan: when to work out, which exercise is next, meal times',
      importance: Importance.high,
    ));
    _ready = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for notification permission (and exact timing on Android).
  /// Returns false if the user said no.
  static Future<bool> requestPermission() async {
    if (!supported) return false;
    await _init();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ok = await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
      return ok ?? false;
    }
    final ok = await _android?.requestNotificationsPermission() ?? true;
    if (!ok) return false;
    // Exact timing keeps "next exercise" alerts in order. If refused, alerts
    // still come, just up to a few minutes late.
    if (await _android?.canScheduleExactNotifications() == false) {
      await _android?.requestExactAlarmsPermission();
    }
    return true;
  }

  /// Removes every plan reminder from this phone.
  static Future<void> cancelAll() async {
    if (!supported) return;
    await _init();
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= _firstId && p.id <= _lastId) await _plugin.cancel(id: p.id);
    }
  }

  /// The payload of the reminder that opened the app, if any.
  static Future<String?> launchPayload() async {
    if (!supported) return null;
    await _init();
    final d = await _plugin.getNotificationAppLaunchDetails();
    return d?.didNotificationLaunchApp == true ? d?.notificationResponse?.payload : null;
  }

  /// Drops the "did you eat?" follow-up once a meal is logged.
  static Future<void> cancelFollowUp(DateTime day, int slot) async {
    if (!supported || slot > 4) return;
    await _init();
    await _plugin.cancel(id: _mealId(day, slot) + 5);
  }

  /// Replaces the reminders with the ones for [plan]. Returns how many were set.
  /// [logged] holds "yyyy-MM-dd#slot" for meals already logged.
  static Future<int> apply(FitnessPlan plan, {Set<String> logged = const {}}) async {
    if (!supported) return 0;
    await _init();
    await cancelAll();
    if (!plan.remindWorkouts && !plan.remindMeals) return 0;

    final exact = defaultTargetPlatform == TargetPlatform.android &&
        (await _android?.canScheduleExactNotifications() ?? false);
    final mode =
        exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;

    var id = _firstId;
    var count = 0;
    Future<void> add(tz.TZDateTime when, String title, String body, DateTimeComponents? repeat,
        {int? fixedId, String payload = 'plan'}) async {
      if (fixedId == null && id >= _mealBase) return;
      await _plugin.zonedSchedule(
        id: fixedId ?? id++,
        title: title,
        body: body,
        scheduledDate: when,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: mode,
        matchDateTimeComponents: repeat,
        payload: payload,
      );
      count++;
    }

    if (plan.remindWorkouts) {
      final (h, m) = parseTime(plan.workoutTime);
      final week = plan.week;
      for (var i = 0; i < week.length; i++) {
        final day = week[i];
        final start = _next(i + 1, h, m); // DateTime.monday == 1
        if (day.rest) {
          await add(start, 'Rest day 🌿', 'Recover today. A light 15-minute walk and some stretching is enough.',
              DateTimeComponents.dayOfWeekAndTime);
          continue;
        }
        final ex = day.exercises;
        await add(
          start,
          'Workout time 💪 ${day.focus}',
          '${ex.length} exercises, about ${day.minutes} min. First: ${ex.first.name} ${ex.first.sets}',
          DateTimeComponents.dayOfWeekAndTime,
        );
        // One alert for each exercise after the first, when the previous one should be done.
        var offset = ex.first.minutes + 1;
        for (var k = 1; k < ex.length; k++) {
          final e = ex[k];
          final next = k + 1 < ex.length ? ' • Next: ${ex[k + 1].name}' : ' • Last one!';
          await add(
            start.add(Duration(minutes: offset)),
            'Now: ${e.name}',
            '${e.sets}${e.how.isNotEmpty ? ' – ${e.how}' : ''}$next',
            DateTimeComponents.dayOfWeekAndTime,
          );
          offset += e.minutes + 1;
        }
        await add(start.add(Duration(minutes: offset)), 'Workout done ✅',
            'Great work today! Drink some water and log your next meal.', DateTimeComponents.dayOfWeekAndTime);
      }
    }

    if (plan.remindMeals) {
      final now = tz.TZDateTime.now(tz.local);
      for (var d = 0; d < 7; d++) {
        final day = DateTime(now.year, now.month, now.day + d);
        final key = '${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
        final menu = plan.mealsFor(day.weekday);
        for (var slot = 0; slot < menu.length && slot < 5; slot++) {
          final meal = menu[slot];
          if (logged.contains('$key#$slot')) continue;
          final at = tz.TZDateTime(tz.local, day.year, day.month, day.day, meal.hour, meal.minute);
          final kcal = meal.kcal > 0 ? ' (~${meal.kcal} kcal)' : '';
          if (at.isAfter(now)) {
            await add(at, '${meal.label} time 🍽️', '${meal.idea}$kcal', null,
                fixedId: _mealId(day, slot), payload: 'meal');
          }
          final follow = at.add(const Duration(minutes: 90));
          if (follow.isAfter(now)) {
            await add(
              follow,
              'Did you eat your ${meal.label.toLowerCase()}? 🤔',
              "It's been 1.5 hours and nothing is logged. Eat something light, or tap to log what you had.",
              null,
              fixedId: _mealId(day, slot) + 5,
              payload: 'meal',
            );
          }
        }
      }
    }
    return count;
  }

  /// Next date with this weekday (1 = Monday) and time, always in the future.
  static tz.TZDateTime _next(int weekday, int h, int m) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
    while (d.weekday != weekday || !d.isAfter(now)) {
      d = tz.TZDateTime(tz.local, d.year, d.month, d.day + 1, h, m);
    }
    return d;
  }
}
