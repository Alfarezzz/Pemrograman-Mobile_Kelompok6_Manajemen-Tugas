import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:taskflow/main.dart';
import 'package:taskflow/models/task.dart';
import 'package:taskflow/utils/notification_helper.dart';

void main() {
  testWidgets('Filter mata kuliah digabung dengan status dan tanggal',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('dexterous.com/flutter/local_notifications'),
            (call) async =>
                call.method == 'pendingNotificationRequests' ? [] : true);
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 12);
    final rows = [
      for (final (id, course, done) in [
        ('Laporan', 'Basis Data', false),
        ('Kuis', 'basis data', true),
        ('Praktikum', 'Pemrograman Mobile', false),
      ])
        jsonEncode(Task(
                id: id,
                title: id,
                course: course,
                taskType: 'Tugas',
                deadline: tomorrow,
                isCompleted: done,
                reminder: TaskReminder.off)
            .toJson()),
    ];
    SharedPreferences.setMockInitialValues(
        {'landingSeen': true, 'tasks': rows});
    await tester.pumpWidget(const TaskFlowApp());
    await tester.pumpAndSettle();
    for (final checkbox in find.byType(Checkbox).evaluate()) {
      final target = tester.getSemantics(find.byWidget(checkbox.widget)).rect;
      expect(target.width, greaterThanOrEqualTo(48));
      expect(target.height, greaterThanOrEqualTo(48));
    }
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final settings =
        tester.getRect(find.widgetWithText(TextButton, 'Atur pengingat'));
    expect(
        settings.top,
        greaterThanOrEqualTo(
            tester.getBottomLeft(find.text('Tenggat terdekat')).dy));
    expect(find.byTooltip('Lihat detail waktu').hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(find.byTooltip('Lihat detail waktu')).dy,
        lessThan(568));
    tester.view.physicalSize = const Size(390, 844);
    tester.platformDispatcher.clearTextScaleFactorTestValue();
    await tester.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pump();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final menu = find.byTooltip('Filter mata kuliah');
    await tap(menu);
    await tap(find.widgetWithText(CheckedPopupMenuItem<String>, 'Basis Data'));
    expect(find.text('Semua  2'), findsOneWidget);
    expect(find.text('Aktif  1'), findsOneWidget);
    await tap(find.text('Selesai  1'));
    expect(find.text('Kuis'), findsOneWidget);
    await tap(find.byTooltip('Minggu berikutnya'));
    expect(find.text('Tidak ada tugas yang cocok dengan filter ini.'),
        findsOneWidget);
    await tap(find.byTooltip('Semua tanggal'));
    await tap(menu);
    await tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Semua mata kuliah'));
    expect(find.text('Semua  3'), findsOneWidget);
    expect(find.text('Kuis'), findsOneWidget);
    final checkbox = find.byType(Checkbox);
    final more = find.byIcon(Icons.more_vert);
    await tap(more);
    expect(find.text('Edit'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(checkbox).value, isTrue);
    await tap(checkbox);
    expect(find.text('Selesai  0'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('Tenggat 90 hari tetap memiliki pengingat pada 24 jam terakhir', () {
    final now = DateTime(2026, 1, 1, 8);
    final deadline = now.add(const Duration(days: 90));
    final times = NotificationHelper.alertTimes(now, deadline);
    expect(times, hasLength(60));
    expect(times.first, DateTime(2026, 1, 2, 7));
    expect(
        times.where(
            (t) => !t.isBefore(deadline.subtract(const Duration(hours: 24)))),
        hasLength(30));
    expect(times.last, deadline.subtract(const Duration(minutes: 15)));
    expect(NotificationHelper.alertTimes(deadline, deadline), isEmpty);
    expect(NotificationHelper.alertTimes(now, deadline, TaskReminder.off),
        isEmpty);
    expect(
        NotificationHelper.alertTimes(now, deadline, TaskReminder.atDeadline),
        [deadline]);
    expect(
        NotificationHelper.alertTimes(now, deadline, TaskReminder.quarterHour),
        [deadline.subtract(const Duration(minutes: 15))]);
  });

  testWidgets('CRUD, filter dan pemulihan tugas pada layar sempit',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final pending = <int, Map<String, dynamic>>{
      99: {'id': 99, 'payload': null}
    };
    var permissionGranted = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async {
      switch (call.method) {
        case 'initialize':
        case 'canScheduleExactNotifications':
          return true;
        case 'areNotificationsEnabled':
        case 'requestNotificationsPermission':
          return permissionGranted;
        case 'zonedSchedule':
          final args = Map<String, dynamic>.from(call.arguments as Map);
          pending[args['id'] as int] = args;
          return null;
        case 'pendingNotificationRequests':
          return pending.values.toList();
        case 'cancel':
          pending.remove(call.arguments['id']);
          return null;
        default:
          throw UnsupportedError(call.method);
      }
    });

    Future<void> tap(Finder finder) async {
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pump();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> reopen() async {
      await tester.pumpWidget(const SizedBox());
      SharedPreferences.resetStatic();
      await tester.pumpWidget(const TaskFlowApp());
      await tester.pumpAndSettle();
    }

    await reopen();
    expect(find.bySemanticsLabel('TaskFlow'), findsOneWidget);
    expect(find.byType(PageView), findsNothing);
    await tap(find.text('Get Started'));
    expect(find.text('Catat tugasmu.'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Ingat sebelum tenggat.'), findsOneWidget);
    expect(find.text('08.45'), findsOneWidget);
    await tester.tap(find.byTooltip('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Centang yang selesai.'), findsOneWidget);
    await tap(find.text('Buka daftar tugas'));
    expect(pending, isEmpty);
    await tap(find.byTooltip('Tambah tugas'));
    await tap(find.text('Buat Tugas'));
    expect(find.text('Judul tugas wajib diisi'), findsOneWidget);
    const course = 'Rekayasa Perangkat Lunak dan Pemrograman Aplikasi Mobile';
    for (final (index, text) in ['Laporan', course, 'Praktikum'].indexed) {
      await tester.enterText(find.byType(TextFormField).at(index), text);
    }
    await tap(find.text('Buat Tugas'));
    expect(find.textContaining('Izin notifikasi belum aktif'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(course), 140,
        scrollable: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down));
    expect(find.text(course), findsOneWidget);
    expect(pending, isEmpty);
    permissionGranted = true;
    await reopen();
    expect(find.text(course), findsOneWidget);
    expect(pending, isNotEmpty);
    expect(find.text('Pengingat berikutnya'), findsOneWidget);
    await tap(find.byTooltip('Lihat detail waktu'));
    expect(find.text('Waktu pengingat'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(
        find.textContaining(
            RegExp(r'Pengingat berbunyi dalam\n.*\d\d:\d\d:\d\d')),
        findsOneWidget);
    await tester.tapAt(const Offset(12, 24));
    await tester.pumpAndSettle();
    expect(find.text('Waktu pengingat'), findsNothing);
    await tap(find.byTooltip('Minggu berikutnya'));
    expect(find.text('Tidak ada tugas pada tanggal ini.'), findsOneWidget);
    await tap(find.byTooltip('Semua tanggal'));
    expect(find.text(course), findsOneWidget);
    await tap(find.text('Atur pengingat'));
    await tap(find.text('Tanpa pengingat'));
    expect(find.text('Pengingat dinonaktifkan.'), findsOneWidget);
    expect(pending, isEmpty);
    expect(find.text('Tenggat terdekat'), findsOneWidget);
    await tap(find.byTooltip('Lihat detail waktu'));
    expect(find.text('Tenggat tugas'), findsOneWidget);
    expect(find.textContaining('Waktu menuju tenggat'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(find.text('Atur pengingat'));
    await tap(find.text('Saat tenggat'));
    expect(find.textContaining('Pengingat diatur untuk'), findsOneWidget);
    expect(pending, hasLength(1));
    await reopen();
    expect(pending, hasLength(1));

    tester.view.physicalSize = const Size(800, 320);
    await tester.pumpAndSettle();
    final addButton = find.byTooltip('Tambah tugas');
    await tester.scrollUntilVisible(addButton, 120,
        scrollable: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down));
    expect(tester.getCenter(addButton).dy,
        closeTo(tester.getCenter(find.text('Daftar tugas')).dy, 1));
    expect(find.byTooltip('Filter mata kuliah'), findsNothing);
    await tap(addButton);
    expect(find.text('Tugas baru'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byIcon(Icons.more_vert), 160,
        scrollable: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down));
    await tap(find.byIcon(Icons.more_vert));
    await tap(find.text('Edit'));
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Laporan revisi');
    await tap(find.text('Simpan Perubahan'));
    await tap(find.byType(Checkbox));
    expect(pending, isEmpty);
    await tap(find.text('Aktif  0'));
    expect(find.text('Semua tugas aktif selesai.'), findsOneWidget);
    await tap(find.text('Selesai  1'));
    expect(find.text('Laporan revisi'), findsOneWidget);
    await tap(find.byType(Checkbox));
    expect(pending, isNotEmpty);
    await tap(find.text('Semua  1'));
    await tap(find.byIcon(Icons.more_vert));
    await tap(find.text('Hapus'));
    await tap(find.text('Hapus'));
    await reopen();
    expect(find.text('Pengingat tugas'), findsOneWidget);
    expect(pending, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}
