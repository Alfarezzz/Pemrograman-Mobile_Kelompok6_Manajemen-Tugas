import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/task.dart';

class NotificationHelper {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static const _limit = 60;
  static final _scheduled = <String, List<DateTime>>{};

  static DateTime? nextFor(String id, DateTime now) =>
      _scheduled[id]?.where((time) => time.isAfter(now)).firstOrNull;

  static Future<String?> sync(List<Task> tasks, {String? changedId}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    if (!_initialized) {
      await _plugin.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ));
      _initialized = true;
    }

    final now = DateTime.now();
    final active = tasks.where((task) =>
        !task.isCompleted &&
        task.reminder != TaskReminder.off &&
        task.deadline.isAfter(now));
    final upcoming = {
      for (final task in active)
        task: alertTimes(now, task.deadline, task.reminder),
    };
    final activeIds = {
      for (final entry in upcoming.entries)
        if (entry.value.isNotEmpty) entry.key.id,
    };
    _scheduled.removeWhere((id, _) => !activeIds.contains(id));
    final occupied = <int>{};
    final pending = <String, List<PendingNotificationRequest>>{};
    for (final request in await _plugin.pendingNotificationRequests()) {
      // Older versions stored only the task ID. Keep those alarms until replacement succeeds.
      final payload = request.payload ?? '';
      final separator = payload.lastIndexOf('|');
      final owner = separator < 0 ? payload : payload.substring(0, separator);
      if (!activeIds.contains(owner)) {
        await _plugin.cancel(request.id);
      } else {
        occupied.add(request.id);
        (pending[owner] ??= []).add(request);
      }
    }

    final missed =
        upcoming.entries.any((e) => e.key.id == changedId && e.value.isEmpty);
    const missedMessage =
        'Waktu pengingat sudah lewat. Pilih Saat tenggat atau ubah tenggat tugas.';
    if (activeIds.isEmpty) {
      return missed ? missedMessage : null;
    }
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()!;
    var allowed = await android.areNotificationsEnabled() == true;
    if (!allowed && activeIds.contains(changedId)) {
      allowed = await android.requestNotificationsPermission() == true;
    }
    if (!allowed) {
      _scheduled.clear();
      return 'Izin notifikasi belum aktif. Aktifkan melalui pengaturan Android untuk menerima pengingat.';
    }
    final exact = await android.canScheduleExactNotifications() == true;
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    const details = NotificationDetails(
        android: AndroidNotificationDetails(
      'taskflow_reminders',
      'Pengingat tugas',
      channelDescription: 'Pengingat untuk tugas Anda',
      importance: Importance.max,
      priority: Priority.high,
    ));

    var id = 1;
    for (final entry in upcoming.entries) {
      final task = entry.key;
      final remaining = pending[task.id] ?? [];
      final title = 'Pengingat Tugas: ${task.title}';
      final body =
          'Tugas ${task.course} jatuh tempo pukul ${task.deadline.hour.toString().padLeft(2, '0')}.${task.deadline.minute.toString().padLeft(2, '0')}.';
      final staged = <int>[];
      try {
        for (final alert in entry.value) {
          if (!alert.isAfter(DateTime.now())) continue;
          final payload =
              '${task.id}|${alert.microsecondsSinceEpoch}:${mode.name}';
          final match = remaining.indexWhere((r) =>
              r.payload == payload && r.title == title && r.body == body);
          if (match >= 0) {
            remaining.removeAt(match);
            continue;
          }
          while (occupied.contains(id)) {
            id++;
          }
          await _plugin.zonedSchedule(
            id,
            title,
            body,
            tz.TZDateTime.from(alert, tz.UTC),
            details,
            payload: payload,
            androidScheduleMode: mode,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
          staged.add(id++);
        }
      } catch (_) {
        for (final newId in staged) {
          await _plugin.cancel(newId);
        }
        rethrow;
      }
      _scheduled[task.id] = entry.value;
      for (final obsolete in remaining) {
        await _plugin.cancel(obsolete.id);
      }
    }
    if (missed) return missedMessage;
    return exact
        ? null
        : 'Pengingat aktif. Waktu pengiriman dapat bergeser sesuai pengaturan Android.';
  }

  static List<DateTime> alertTimes(DateTime now, DateTime deadline,
      [TaskReminder reminder = TaskReminder.automatic]) {
    if (!deadline.isAfter(now) || reminder == TaskReminder.off) return [];
    if (reminder == TaskReminder.atDeadline) return [deadline];
    if (reminder == TaskReminder.quarterHour) {
      final time = deadline.subtract(const Duration(minutes: 15));
      return time.isAfter(now) ? [time] : [];
    }
    final urgent = <DateTime>[
      for (var hour = 24; hour > 2; hour--)
        deadline.subtract(Duration(hours: hour)),
      for (var minute = 120; minute >= 15; minute -= 15)
        deadline.subtract(Duration(minutes: minute)),
    ].where((time) => time.isAfter(now)).toList();
    final daily = <DateTime>[];
    final cutoff = deadline.subtract(const Duration(hours: 24));
    var day = DateTime(now.year, now.month, now.day, 7);
    while (day.isBefore(cutoff) && daily.length < _limit - urgent.length) {
      if (day.isAfter(now)) daily.add(day);
      day = DateTime(day.year, day.month, day.day + 1, 7);
    }
    return [...daily, ...urgent];
  }
}
