import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:taskflow/main.dart';
import 'package:taskflow/models/task.dart';
import 'package:taskflow/utils/notification_helper.dart';

const notifications =
    MethodChannel('dexterous.com/flutter/local_notifications');

void main() {
  testWidgets('Sinkronisasi yang gagal menjaga alarm lama dan aman diulang',
      (tester) async {
    final first = Task(
        id: 'A',
        title: 'Laporan',
        course: 'Mobile',
        taskType: 'Tugas',
        deadline: DateTime.now().add(const Duration(hours: 2, minutes: 10)),
        reminder: TaskReminder.atDeadline);
    final second = first.copyWith(id: 'B', title: 'Kuis');
    final pending = <int, Map<String, dynamic>>{
      50: {'id': 50, 'payload': first.id}, // Format sebelum migrasi.
    };
    var writes = 0;
    int? failAt;
    var allowed = false;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(notifications, (call) async {
      switch (call.method) {
        case 'pendingNotificationRequests':
          return pending.values.toList();
        case 'areNotificationsEnabled':
          return allowed;
        case 'zonedSchedule':
          if (++writes == failAt) throw PlatformException(code: 'alarm-failed');
          final args = Map<String, dynamic>.from(call.arguments as Map);
          pending[args['id'] as int] = args;
          return null;
        case 'cancel':
          pending.remove(call.arguments['id']);
          return null;
        default:
          return true;
      }
    });
    await NotificationHelper.sync([first, second]);
    expect(pending.keys, [50]);
    allowed = true;
    await NotificationHelper.sync([first, second]);
    expect(pending, hasLength(2));
    expect(pending.containsKey(50), isFalse);
    final previous = Map.of(pending);
    final secondId = pending.entries
        .singleWhere((e) => e.value['title'] == 'Pengingat Tugas: Kuis')
        .key;
    final changed = first.copyWith(reminder: TaskReminder.automatic);
    failAt = writes + 2;
    await expectLater(NotificationHelper.sync([changed, second]),
        throwsA(isA<PlatformException>()));
    expect(pending, previous);

    await NotificationHelper.sync([changed, second]);
    final times =
        NotificationHelper.alertTimes(DateTime.now(), changed.deadline);
    expect(pending, hasLength(times.length + 1));
    expect(pending[secondId], previous[secondId]);
    expect(NotificationHelper.nextFor('A', DateTime.now()), times.first);
    final beforeResume = writes;
    final afterRetry = Map.of(pending);
    await NotificationHelper.sync([changed, second]);
    expect(writes, beforeResume);
    expect(pending, afterRetry);
    await NotificationHelper.sync(
        [changed.copyWith(isCompleted: true), second]);
    expect(pending.keys, [secondId]);
  });

  testWidgets('Draf tambah dan edit tetap terbuka hingga penyimpanan berhasil',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 940);
    addTearDown(tester.view.reset);
    final disk = <String, Object>{'flutter.landingSeen': true};
    final attempts = <Task>[];
    var result = Completer<bool>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/shared_preferences'),
        (call) async {
      if (call.method == 'getAll') return disk;
      if (call.method != 'setStringList') throw UnsupportedError(call.method);
      final rows = List<String>.from(call.arguments['value'] as List);
      attempts.add(Task.fromJson(jsonDecode(rows.single)));
      if (!await result.future) return false;
      disk['flutter.tasks'] = rows;
      return true;
    });
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        notifications,
        (call) async =>
            call.method == 'pendingNotificationRequests' ? [] : true);
    await tester.pumpWidget(const TaskFlowApp());
    await tester.pumpAndSettle();

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Tambah tugas'));
    for (final (i, value)
        in ['Laporan', 'Mobile', 'Praktikum', 'Bab 2'].indexed) {
      await tester.enterText(find.byType(TextFormField).at(i), value);
    }
    await tap(find.text('Otomatis'));
    await tap(find.text('Tanpa pengingat'));
    for (final editing in [false, true]) {
      if (editing) {
        await tap(find.byIcon(Icons.more_vert));
        await tap(find.text('Edit'));
        await tester.enterText(
            find.byType(TextFormField).first, 'Laporan revisi');
      }
      final button = find.text(editing ? 'Simpan Perubahan' : 'Buat Tugas');
      result = Completer<bool>();
      await tap(button);
      expect(find.text('Menyimpan…'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Menyimpan…'), findsOneWidget);
      result.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Perubahan tugas gagal disimpan. Coba lagi.'),
          findsOneWidget);
      expect(find.text(editing ? 'Laporan revisi' : 'Laporan'), findsOneWidget);
      expect(find.text('Bab 2'), findsOneWidget);
      expect(find.text('Tanpa pengingat'), findsOneWidget);
      final failed = attempts.last;
      if (!editing) {
        expect(disk.containsKey('flutter.tasks'), isFalse);
      } else {
        expect(
            jsonDecode((disk['flutter.tasks'] as List<String>).single)['title'],
            'Laporan');
      }
      result = Completer<bool>()..complete(true);
      await tap(button);
      expect(button, findsNothing);
      final saved = Task.fromJson(
          jsonDecode((disk['flutter.tasks'] as List<String>).single));
      expect(saved.toJson(), failed.toJson());
    }
    expect(attempts, hasLength(4));
    await tester.pumpWidget(const SizedBox());
  });
}
