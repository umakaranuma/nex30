import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/dates.dart';
import '../domain/catalog.dart';
import '../domain/schedule.dart';

class Reminder {
  const Reminder(this.at, this.title, this.body);
  final DateTime at;
  final String title;
  final String body;
}

/// A morning overview and an evening check-in (both optional), plus reminders
/// set on single steps, only for days that still have something to do.
/// [praise] is said tomorrow morning, after a good day today.
List<Reminder> buildReminders(
  Planner planner, {
  required String? overviewTime,
  required DateTime now,
  String? eveningTime,
  String? praise,
  bool weeklyPlanning = false,
  int days = 14,
  int limit = 60,
}) {
  DateTime at(DateTime day, String time) {
    final parts = time.split(':');
    return DateTime(
      day.year,
      day.month,
      day.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  final out = <Reminder>[];
  for (var i = 0; i < days; i++) {
    final day = addDays(planner.today, i);
    final open = [
      for (final item in planner.itemsOn(day))
        if (!item.completed && !item.skipped) item,
    ];
    // Praise is for the morning after, whatever else that day holds.
    if (i == 1 && praise != null && overviewTime == null) {
      out.add(Reminder(at(day, '08:00'), praise, 'Keep it going today.'));
    }
    if (open.isEmpty) continue;
    final one = open.length == 1 && !_private(open.single)
        ? open.single.action.title
        : null;
    if (overviewTime != null) {
      out.add(
        Reminder(
          at(day, overviewTime),
          i == 1 && praise != null ? praise : 'Your plan for today',
          one != null
              ? '$one is on your list.'
              : open.length == 1
              ? 'You have one small step today.'
              : 'You have ${open.length} small steps today.',
        ),
      );
    }
    if (eveningTime != null) {
      out.add(
        Reminder(
          at(day, eveningTime),
          'Did you do it today?',
          one != null
              ? '$one is still open. A tick takes a second.'
              : open.length == 1
              ? 'One small step is still open.'
              : '${open.length} small steps are still open.',
        ),
      );
    }
    for (final item in open) {
      final time = item.action.reminderTime;
      if (time != null) {
        out.add(
          _private(item)
              ? Reminder(
                  at(day, time),
                  'Your check-in',
                  'Open Nex30 when you are ready.',
                )
              : Reminder(
                  at(day, time),
                  item.action.title,
                  // Their own reason is the best nudge there is.
                  (item.goal.visionWhy ?? '').isEmpty
                      ? item.goal.title
                      : 'For: ${item.goal.visionWhy}',
                ),
        );
      }
    }
  }
  if (weeklyPlanning) {
    for (var i = 0; i < days; i++) {
      final day = addDays(planner.today, i);
      if (day.weekday != DateTime.sunday) continue;
      out.add(
        Reminder(
          at(day, '18:00'),
          'Plan your week',
          'Two minutes to keep or adjust next week.',
        ),
      );
    }
  }
  out.removeWhere((r) => !r.at.isAfter(now));
  out.sort((a, b) => a.at.compareTo(b.at));
  // iOS keeps at most 64 pending notifications.
  return out.take(limit).toList();
}

/// Anything about drinking is kept off the lock screen.
bool _private(DayItem item) =>
    item.goal.resolution == 'drinking' ||
    mentionsAlcohol('${item.goal.title} ${item.action.title}');

/// Local notifications. One-off notifications are scheduled for the coming days
/// and refreshed on every launch.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (e) {
      debugPrint('Unknown timezone, reminders use UTC: $e');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_nex30'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  Future<bool> requestPermission() async {
    if (!supported) return false;
    await _init();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  Future<void> reschedule(List<Reminder> reminders) async {
    if (!supported) return;
    await _init();
    await _plugin.cancelAll();

    var id = 0;
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: id++,
        title: r.title,
        body: r.body,
        scheduledDate: tz.TZDateTime(
          tz.local,
          r.at.year,
          r.at.month,
          r.at.day,
          r.at.hour,
          r.at.minute,
        ),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'habit_reminders',
            'Reminders',
            channelDescription: 'Your daily overview and action reminders',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        // Inexact: no exact-alarm permission, which Play restricts.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
