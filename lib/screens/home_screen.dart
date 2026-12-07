import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/notification_helper.dart';
import 'add_task_screen.dart';
import 'landing_screen.dart';
import 'reminder_clock.dart';

enum TaskFilter { semua, aktif, selesai }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  List<Task> tasks = [];
  static const _storageKey = 'tasks';
  final _clock = ValueNotifier(DateTime.now());
  bool _busy = true;
  bool _loadFailed = false;
  bool? _showLanding;
  String? _notice;
  TaskFilter _currentFilter = TaskFilter.semua;
  String _course = '';
  DateTime? _day;
  late Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final dayChanged = !DateUtils.isSameDay(_clock.value, now);
      _clock.value = now;
      if (dayChanged) setState(() {});
    });
    _loadTasks();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer.cancel();
    _clock.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_busy &&
        !_loadFailed &&
        tasks.isNotEmpty) {
      _loadTasks();
    }
  }

  Future<void> _loadTasks() async {
    setState(() {
      _busy = true;
      _loadFailed = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      // A failed write can still update the SharedPreferences memory cache.
      await prefs.reload();
      _showLanding ??= prefs.getBool('landingSeen') != true;
      final rows = prefs.getStringList(_storageKey) ?? [];
      final restored =
          rows.map((row) => Task.fromJson(jsonDecode(row))).toList();
      if (!mounted) return;
      setState(() => _replaceTasks(restored));
      await _syncReminders();
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _enterTasks() async {
    setState(() => _showLanding = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('landingSeen', true);
    } catch (_) {
      // The task list remains accessible if this preference cannot be saved.
    }
  }

  Future<void> _syncReminders({String? changedId}) async {
    String? message;
    try {
      message = await NotificationHelper.sync(tasks, changedId: changedId);
    } catch (_) {
      message =
          'Pengingat gagal diperbarui. Buka kembali TaskFlow untuk mencoba lagi.';
    }
    if (mounted) setState(() => _notice = message);
  }

  Future<bool> _save(List<Task> next, String id, {bool added = false}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setStringList(
          _storageKey, next.map((t) => jsonEncode(t.toJson())).toList())) {
        throw StateError('Gagal menyimpan tugas');
      }
      if (!mounted) return false;
      setState(() {
        _replaceTasks(next);
        if (added && _course != _courseKey(next.last)) _course = '';
        if (next.isEmpty ||
            (added && !DateUtils.isSameDay(_day, next.last.deadline))) {
          _day = null;
        }
        if (added && _currentFilter == TaskFilter.selesai) {
          _currentFilter = TaskFilter.aktif;
        }
      });
      await _syncReminders(changedId: id);
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Perubahan tugas gagal disimpan. Coba lagi.')));
      }
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openTaskForm([Task? existing]) {
    Navigator.push<void>(
        context,
        MaterialPageRoute(
            builder: (_) => AddTaskScreen(
                  initialDay: _day,
                  task: existing,
                  onSave: (draft) => existing == null
                      ? _save([...tasks, draft], draft.id, added: true)
                      : _save(
                          [for (final t in tasks) t.id == draft.id ? draft : t],
                          draft.id),
                )));
  }

  String _courseKey(Task task) => task.course.trim().toLowerCase();

  void _replaceTasks(List<Task> next) {
    tasks = next;
    if (!next.any((task) => _courseKey(task) == _course)) _course = '';
  }

  Future<void> _changeReminder(Task task) async {
    final choice =
        await showReminderPicker(context, task.reminder, task.deadline);
    if (mounted && choice != null) {
      final saved = await _save([
        for (final t in tasks)
          t.id == task.id ? t.copyWith(reminder: choice) : t
      ], task.id);
      if (!mounted || !saved || _notice != null) return;
      final now = DateTime.now();
      final next = NotificationHelper.nextFor(task.id, now);
      final message = choice == TaskReminder.off
          ? 'Pengingat dinonaktifkan.'
          : next == null
              ? 'Pilihan pengingat disimpan.'
              : 'Pengingat diatur untuk ${AppTheme.dayLabel(context, next, now).toLowerCase()}, ${AppTheme.timeLabel(context, next)}.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showLanding == true) return LandingScreen(onEnter: _enterTasks);
    if (_showLanding == null && _busy) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final colors = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final courses = <String, String>{};
    for (final task in tasks) {
      final key = _courseKey(task);
      if (key.isNotEmpty) courses.putIfAbsent(key, () => task.course.trim());
    }
    final courseKeys = courses.keys.toList()..sort();
    final dated = tasks.where((t) =>
        (_course.isEmpty || _course == _courseKey(t)) &&
        (_day == null || DateUtils.isSameDay(_day, t.deadline)));
    final current = dated
        .where((t) =>
            _currentFilter == TaskFilter.semua ||
            t.isCompleted == (_currentFilter == TaskFilter.selesai))
        .toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));
    final active = tasks.any((t) => !t.isCompleted);
    final style = Theme.of(context).textTheme;
    return Scaffold(
        body: SafeArea(
            child: _loadFailed
                ? Center(
                    child: TextButton(
                        onPressed: _loadTasks,
                        child: const Text('Daftar gagal dibaca · Coba lagi')))
                : AbsorbPointer(
                    absorbing: _busy,
                    child: CustomScrollView(slivers: [
                      SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                          sliver: SliverList.list(children: [
                            Row(children: [
                              Container(
                                width: 32,
                                height: 32,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                    color: colors.secondaryContainer,
                                    borderRadius: BorderRadius.circular(10)),
                                child: Icon(Icons.notifications_none_rounded,
                                    size: 21,
                                    color: colors.onSecondaryContainer),
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                  child: Text('TaskFlow',
                                      style: style.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -.8))),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(
                                      MaterialLocalizations.of(context)
                                          .formatMediumDate(now),
                                      semanticsLabel:
                                          MaterialLocalizations.of(context)
                                              .formatFullDate(now),
                                      textAlign: TextAlign.end,
                                      style: style.labelSmall?.copyWith(
                                          color: colors.onSurfaceVariant))),
                            ]),
                            const SizedBox(height: 20),
                            if (tasks.isEmpty && _busy)
                              const LinearProgressIndicator()
                            else if (tasks.isEmpty)
                              _reminderPanel(
                                label: 'Pengingat tugas',
                                title: 'Jadwalkan tugas pertama',
                                detail:
                                    'Ketuk + di daftar tugas, lalu pilih tenggat dan waktu pengingat.',
                              )
                            else if (active)
                              ValueListenableBuilder(
                                  valueListenable: _clock,
                                  builder: (_, time, __) => _reminderHero(time))
                            else
                              _reminderPanel(
                                label: 'Pengingat tugas',
                                title: 'Semua tugas selesai',
                                detail:
                                    'Pengingat untuk tugas yang selesai sudah dihentikan.',
                              ),
                            if (_notice != null)
                              Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child:
                                      Text(_notice!, style: style.bodyMedium)),
                            const SizedBox(height: 16),
                            _weekStrip(now),
                            const SizedBox(height: 14),
                            Row(children: [
                              Expanded(
                                  child: Text(
                                      _day == null
                                          ? 'Daftar tugas'
                                          : AppTheme.dayLabel(
                                              context, _day!, now),
                                      style: style.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w800))),
                              if (_day != null)
                                IconButton(
                                    tooltip: 'Semua tanggal',
                                    onPressed: () => setState(() {
                                          _day = null;
                                        }),
                                    icon: const Icon(Icons.close, size: 18)),
                              if (courseKeys.length > 1 || _course.isNotEmpty)
                                PopupMenuButton<String>(
                                  tooltip: 'Filter mata kuliah',
                                  icon: Icon(Icons.filter_list,
                                      color: _course.isEmpty
                                          ? colors.onSurfaceVariant
                                          : colors.primary),
                                  onSelected: (key) =>
                                      setState(() => _course = key),
                                  itemBuilder: (_) => [
                                    for (final key in ['', ...courseKeys])
                                      CheckedPopupMenuItem(
                                        value: key,
                                        checked: key == _course,
                                        child: Text(courses[key] ??
                                            'Semua mata kuliah'),
                                      ),
                                  ],
                                ),
                              IconButton.filled(
                                  tooltip: 'Tambah tugas',
                                  onPressed: _busy ? null : _openTaskForm,
                                  icon: const Icon(Icons.add)),
                            ]),
                            if (tasks.isNotEmpty) ...[
                              if (_course.isNotEmpty)
                                Text(courses[_course]!,
                                    style: style.labelLarge),
                              Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    _filter('Semua', TaskFilter.semua,
                                        dated.length),
                                    _filter(
                                        'Aktif',
                                        TaskFilter.aktif,
                                        dated
                                            .where((t) => !t.isCompleted)
                                            .length),
                                    _filter(
                                        'Selesai',
                                        TaskFilter.selesai,
                                        dated
                                            .where((t) => t.isCompleted)
                                            .length),
                                  ]),
                            ],
                            if (current.isEmpty && !_busy)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 18),
                                  child: Text(
                                      _course.isNotEmpty
                                          ? 'Tidak ada tugas yang cocok dengan filter ini.'
                                          : _day != null
                                              ? 'Tidak ada tugas pada tanggal ini.'
                                              : tasks.isEmpty
                                                  ? 'Belum ada tugas.'
                                                  : _currentFilter ==
                                                          TaskFilter.aktif
                                                      ? 'Semua tugas aktif selesai.'
                                                      : 'Belum ada tugas yang selesai.',
                                      style: style.bodyMedium)),
                          ])),
                      SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 4, 12, 16),
                          sliver: SliverList.separated(
                            itemCount: current.length,
                            separatorBuilder: (_, __) =>
                                const Divider(indent: 56, endIndent: 6),
                            itemBuilder: (_, i) => _taskRow(current[i]),
                          )),
                    ]))));
  }

  Widget _weekStrip(DateTime now) {
    final colors = Theme.of(context).colorScheme;
    final local = MaterialLocalizations.of(context);
    final anchor = _day ?? now;
    final monday =
        DateTime(anchor.year, anchor.month, anchor.day - anchor.weekday + 1);
    final days = List.generate(
        7, (i) => DateTime(monday.year, monday.month, monday.day + i));
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    void move(int step) => setState(() {
          _day = DateTime(anchor.year, anchor.month, anchor.day + step * 7);
        });
    return Material(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: Column(children: [
              Row(children: [
                Expanded(
                    child: Text(
                        '${days.first.month == days.last.month ? days.first.day : local.formatShortMonthDay(days.first)} – ${local.formatShortDate(days.last)}',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 16, fontWeight: FontWeight.w700))),
                IconButton(
                    tooltip: 'Minggu sebelumnya',
                    onPressed: () => move(-1),
                    icon: const Icon(Icons.chevron_left, size: 20)),
                IconButton(
                    tooltip: 'Minggu berikutnya',
                    onPressed: () => move(1),
                    icon: const Icon(Icons.chevron_right, size: 20)),
              ]),
              LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                          width: math.max(box.maxWidth, 7 * 44 * scale),
                          child: Row(children: [
                            for (final day in days)
                              Expanded(child: Builder(builder: (context) {
                                final selected = DateUtils.isSameDay(day, _day);
                                final today = DateUtils.isSameDay(day, now);
                                final hasTask = tasks.any((t) =>
                                    !t.isCompleted &&
                                    DateUtils.isSameDay(t.deadline, day));
                                return Semantics(
                                    button: true,
                                    selected: selected,
                                    label: local.formatFullDate(day),
                                    child: InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => setState(() {
                                              _day = selected ? null : day;
                                            }),
                                        child: ExcludeSemantics(
                                            child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        vertical: 5),
                                                child: Column(children: [
                                                  Text(
                                                      local
                                                          .formatMediumDate(day)
                                                          .split(',')
                                                          .first,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelSmall),
                                                  const SizedBox(height: 5),
                                                  Container(
                                                      alignment:
                                                          Alignment.center,
                                                      width: 32 * scale,
                                                      height: 32 * scale,
                                                      decoration: BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color: selected
                                                              ? colors.primary
                                                              : today
                                                                  ? colors
                                                                      .secondaryContainer
                                                                  : Colors
                                                                      .transparent),
                                                      child: Text('${day.day}',
                                                          style: TextStyle(
                                                              color: selected
                                                                  ? colors
                                                                      .onPrimary
                                                                  : today
                                                                      ? colors
                                                                          .onSecondaryContainer
                                                                      : colors
                                                                          .onSurface,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700))),
                                                  const SizedBox(height: 4),
                                                  Container(
                                                      width: 4,
                                                      height: 4,
                                                      decoration: BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color: hasTask
                                                              ? colors.primary
                                                              : Colors
                                                                  .transparent)),
                                                ])))));
                              })),
                          ])))),
            ])));
  }

  Widget _reminderPanel({
    required String label,
    required String title,
    required String detail,
    VoidCallback? action,
    VoidCallback? openClock,
    DateTime? time,
    DateTime? now,
    bool overdue = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ink = overdue ? colors.onErrorContainer : colors.onPrimaryContainer;
    final accent = overdue ? colors.error : colors.primary;
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(32));
    return Material(
      color: overdue ? colors.errorContainer : colors.primaryContainer,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 20, 16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(label,
                    style: theme.textTheme.labelLarge?.copyWith(color: ink)),
                if (time != null)
                  TextButton.icon(
                      onPressed: action,
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: const Text('Atur pengingat'),
                      style: TextButton.styleFrom(
                          foregroundColor: ink,
                          textStyle: theme.textTheme.labelMedium)),
              ]),
          const SizedBox(height: 10),
          if (time != null) ...[
            Tooltip(
                message: 'Lihat detail waktu',
                child: InkWell(
                    onTap: openClock,
                    borderRadius: BorderRadius.circular(12),
                    child: Row(children: [
                      Expanded(
                          child: Row(children: [
                        Flexible(child: ReminderClock(time, color: ink)),
                        const SizedBox(width: 4),
                        Icon(Icons.open_in_full_rounded, size: 16, color: ink),
                      ])),
                      const SizedBox(width: 8),
                      SizedBox.square(
                          dimension: 58,
                          child:
                              CustomPaint(painter: _Dial(time, accent, ink))),
                    ]))),
            const SizedBox(height: 4),
            Text(AppTheme.dayLabel(context, time, now!),
                style: theme.textTheme.labelLarge?.copyWith(color: ink)),
            const SizedBox(height: 14),
            Divider(color: ink.withValues(alpha: .18)),
            const SizedBox(height: 12),
          ],
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: time == null ? 25 : 17,
                  fontWeight: FontWeight.w700,
                  color: ink)),
          const SizedBox(height: 2),
          Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: ink)),
        ]),
      ),
    );
  }

  Widget _reminderHero(DateTime now) {
    final active = tasks.where((t) => !t.isCompleted);
    var focus = active.first;
    DateTime? next;
    for (final t in active) {
      final alert = NotificationHelper.nextFor(t.id, now);
      if (alert != null && (next == null || alert.isBefore(next))) {
        focus = t;
        next = alert;
      } else if (next == null && t.deadline.isBefore(focus.deadline)) {
        focus = t;
      }
    }
    final time = next ?? focus.deadline;
    final label = next != null
        ? 'Pengingat berikutnya'
        : time.isBefore(now)
            ? 'Tenggat terlewat'
            : 'Tenggat terdekat';
    final due =
        '${AppTheme.dayLabel(context, focus.deadline, now)}, ${AppTheme.timeLabel(context, focus.deadline)}';
    return _reminderPanel(
      label: label,
      title: focus.title,
      detail: next != null ? 'Tenggat · $due' : focus.reminder.label,
      now: now,
      overdue: next == null && time.isBefore(now),
      time: time,
      action: () => _changeReminder(focus),
      openClock: () => showClockDetail(context,
          time: time,
          deadline: focus.deadline,
          title: focus.title,
          isReminder: next != null,
          clock: _clock),
    );
  }

  Widget _filter(String label, TaskFilter filter, int count) {
    final selected = _currentFilter == filter;
    return ChoiceChip(
        label: Text('$label  $count'),
        selected: selected,
        onSelected: (_) => setState(() => _currentFilter = filter));
  }

  Widget _taskRow(Task task) {
    final colors = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme;
    final now = DateTime.now();
    final late = !task.isCompleted && task.deadline.isBefore(now);
    final date = MaterialLocalizations.of(context)
        .formatMonthYear(task.deadline)
        .split(' ')
        .first;
    return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
              width: 48,
              padding: const EdgeInsets.symmetric(vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: task.isCompleted
                      ? colors.secondaryContainer
                      : late
                          ? colors.errorContainer
                          : colors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10)),
              child: Column(children: [
                Text(date.substring(0, 3),
                    style:
                        style.labelSmall?.copyWith(fontSize: 10, height: 1.1)),
                Text('${task.deadline.day}',
                    style: style.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
              ])),
          const SizedBox(width: 10),
          Expanded(
              child: InkWell(
                  onTap: () => _openTaskForm(task),
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(task.course, style: style.labelSmall),
                            const SizedBox(height: 3),
                            Text(task.title,
                                style: style.titleLarge?.copyWith(
                                    fontSize: 15,
                                    height: 1.3,
                                    fontWeight: FontWeight.w700,
                                    color: task.isCompleted
                                        ? colors.onSurfaceVariant
                                        : colors.onSurface,
                                    decoration: task.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null)),
                            const SizedBox(height: 4),
                            ValueListenableBuilder(
                                valueListenable: _clock,
                                builder: (_, now, __) {
                                  final delta = task.deadline.difference(now);
                                  final minutes =
                                      (delta.inMilliseconds.abs() / 60000)
                                          .ceil();
                                  final span = minutes < 60
                                      ? '$minutes mnt'
                                      : minutes < 1440
                                          ? '${minutes ~/ 60} jam ${minutes % 60} mnt'
                                          : '${minutes ~/ 1440} hari';
                                  final due = AppTheme.timeLabel(
                                      context, task.deadline);
                                  final status = task.isCompleted
                                      ? 'Selesai'
                                      : delta.isNegative
                                          ? 'Lewat $span'
                                          : 'Sisa $span';
                                  return Text('$due  ·  $status',
                                      style: style.labelSmall?.copyWith(
                                          color: delta.isNegative &&
                                                  !task.isCompleted
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .error
                                              : colors.onSurfaceVariant));
                                }),
                          ])))),
          Checkbox(
              value: task.isCompleted,
              shape: const CircleBorder(),
              activeColor: colors.primary,
              visualDensity: VisualDensity.standard,
              materialTapTargetSize: MaterialTapTargetSize.padded,
              semanticLabel: task.isCompleted
                  ? 'Aktifkan kembali ${task.title}'
                  : 'Selesaikan ${task.title}',
              onChanged: (value) {
                if (value != null) {
                  _save([
                    for (final t in tasks)
                      t.id == task.id ? t.copyWith(isCompleted: value) : t
                  ], task.id);
                }
              }),
          PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert, size: 18),
              padding: EdgeInsets.zero,
              position: PopupMenuPosition.under,
              onSelected: (v) {
                if (v == 'edit') _openTaskForm(task);
                if (v == 'reminder') _changeReminder(task);
                if (v == 'delete') _confirmDelete(task);
              },
              itemBuilder: (_) => [
                    const PopupMenuItem(value: 'edit', child: Text('Edit')),
                    if (!task.isCompleted)
                      const PopupMenuItem(
                          value: 'reminder', child: Text('Atur pengingat')),
                    PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error))),
                  ]),
        ]));
  }

  Future<void> _confirmDelete(Task task) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Hapus Tugas?'),
          content: const Text('Tugas ini akan dihapus secara permanen.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                'Hapus',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ],
        );
      },
    );

    if (mounted && confirm == true) {
      await _save(tasks.where((t) => t.id != task.id).toList(), task.id);
    }
  }
}

class _Dial extends CustomPainter {
  const _Dial(this.time, this.accent, this.ink);
  final DateTime time;
  final Color accent;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final edge = Path();
    for (var i = 0; i < 160; i++) {
      final angle = i * math.pi / 80;
      final r = radius * (.93 + .07 * math.cos(8 * angle));
      final x = r * math.cos(angle);
      final y = r * math.sin(angle);
      if (i == 0) {
        edge.moveTo(x, y);
      } else {
        edge.lineTo(x, y);
      }
    }
    canvas.drawPath(
        edge..close(), Paint()..color = accent.withValues(alpha: .17));
    final hand = Paint()
      ..color = ink
      ..strokeCap = StrokeCap.round;
    void drawHand(double angle, double length, double width) {
      canvas.drawLine(
          Offset.zero,
          Offset(math.sin(angle) * length, -math.cos(angle) * length),
          hand..strokeWidth = width);
    }

    drawHand(
        (time.hour % 12 + time.minute / 60) * math.pi / 6, radius * .39, 3.5);
    drawHand(time.minute * math.pi / 30, radius * .65, 2.5);
  }

  @override
  bool shouldRepaint(_Dial old) =>
      old.time != time || old.accent != accent || old.ink != ink;
}
