import 'package:flutter/material.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/notification_helper.dart';

Future<TaskReminder?> showReminderPicker(
    BuildContext context, TaskReminder current, DateTime deadline) {
  final colors = Theme.of(context).colorScheme;
  final now = DateTime.now();
  return showModalBottomSheet<TaskReminder>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Waktu pengingat',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                      'Tenggat · ${AppTheme.dayLabel(context, deadline, now)}, ${AppTheme.timeLabel(context, deadline)}',
                      style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 16),
                  for (final option in TaskReminder.values)
                    Builder(builder: (context) {
                      final selected = option == current;
                      final first =
                          NotificationHelper.alertTimes(now, deadline, option)
                              .firstOrNull;
                      final subtitle = option == TaskReminder.off
                          ? null
                          : first == null
                              ? 'Waktu pengingat sudah lewat'
                              : '${option == TaskReminder.automatic ? 'Mulai ' : ''}${AppTheme.dayLabel(context, first, now)}, ${AppTheme.timeLabel(context, first)}';
                      return ListTile(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20)),
                          selectedTileColor: colors.secondaryContainer,
                          title: Text(option.label),
                          subtitle: subtitle == null ? null : Text(subtitle),
                          trailing: Icon(
                              selected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 19,
                              color: selected
                                  ? colors.onSecondaryContainer
                                  : colors.onSurfaceVariant),
                          selectedColor: colors.onSecondaryContainer,
                          selected: selected,
                          onTap: () => Navigator.pop(context, option));
                    }),
                ]),
          )));
}

class AddTaskScreen extends StatefulWidget {
  final Task? task;
  final DateTime? initialDay;
  final Future<bool> Function(Task) onSave;

  const AddTaskScreen(
      {super.key, this.task, this.initialDay, required this.onSave});

  @override
  State<AddTaskScreen> createState() => _AddTaskScreenState();
}

class _AddTaskScreenState extends State<AddTaskScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _courseController = TextEditingController();
  final _taskTypeController = TextEditingController();
  late final _taskId =
      widget.task?.id ?? DateTime.now().millisecondsSinceEpoch.toString();

  late DateTime _selectedDeadline;
  late TaskReminder _reminder;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reminder = widget.task?.reminder ?? TaskReminder.automatic;
    if (widget.task != null) {
      _titleController.text = widget.task!.title;
      _descController.text = widget.task!.description ?? '';
      _courseController.text = widget.task!.course;
      _taskTypeController.text = widget.task!.taskType;
      _selectedDeadline = widget.task!.deadline;
    } else if (widget.initialDay case final day?) {
      _selectedDeadline = DateTime(day.year, day.month, day.day, 23, 59);
    } else {
      _selectedDeadline = DateTime.now().add(const Duration(days: 1));
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _courseController.dispose();
    _taskTypeController.dispose();
    super.dispose();
  }

  void _pickDateTime() async {
    final oneYearAgo = DateTime.now().subtract(const Duration(days: 365));
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDeadline,
      firstDate: _selectedDeadline.isBefore(oneYearAgo)
          ? _selectedDeadline
          : oneYearAgo,
      lastDate: DateTime(2100),
    );

    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_selectedDeadline),
      );

      if (time != null && mounted) {
        setState(() {
          _selectedDeadline = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
        });
      }
    }
  }

  Future<void> _saveTask() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final newTask = Task(
        id: _taskId,
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        course: _courseController.text.trim(),
        taskType: _taskTypeController.text.trim(),
        deadline: _selectedDeadline,
        isCompleted: widget.task?.isCompleted ?? false,
        reminder: _reminder,
      );
      final saved = await widget.onSave(newTask);
      if (mounted && saved) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(String label, TextEditingController controller,
      {bool optional = false}) {
    final title = controller == _titleController;
    return TextFormField(
        controller: controller,
        minLines: 1,
        maxLines: optional || title ? 3 : 1,
        style: title
            ? Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 24, height: 1.25, fontWeight: FontWeight.w700)
            : null,
        decoration: InputDecoration(
          labelText: label,
          floatingLabelBehavior: FloatingLabelBehavior.always,
          hintText: title ? 'Nama tugas' : null,
        ),
        validator: optional
            ? null
            : (v) => v == null || v.trim().isEmpty
                ? (title ? 'Judul tugas wajib diisi' : '$label wajib diisi')
                : null);
  }

  Widget _scheduleTile(String label, String value, IconData icon, Color color,
          VoidCallback open) =>
      Material(
          color: color,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
              onTap: open,
              child: Padding(
                  padding: const EdgeInsets.all(13),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(icon, size: 20),
                          const Spacer(),
                          const Icon(Icons.chevron_right, size: 16)
                        ]),
                        const SizedBox(height: 14),
                        Text(label,
                            style: Theme.of(context).textTheme.labelSmall),
                        const SizedBox(height: 3),
                        Text(value,
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                      ]))));

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final editing = widget.task != null;
    final now = DateTime.now();
    final first =
        NotificationHelper.alertTimes(now, _selectedDeadline, _reminder)
            .firstOrNull;
    final completed = widget.task?.isCompleted == true;
    final day = AppTheme.dayLabel(context, _selectedDeadline, now);
    final time = AppTheme.timeLabel(context, _selectedDeadline);
    final String preview;
    if (completed) {
      preview = 'Tugas selesai. Pengingat dijeda.';
    } else if (_reminder == TaskReminder.off) {
      preview = 'Tugas disimpan tanpa notifikasi.';
    } else if (first == null) {
      preview =
          'Waktu pengingat sudah lewat. Ubah tenggat atau pilih waktu lain.';
    } else {
      preview =
          'Pengingat pertama · ${AppTheme.dayLabel(context, first, now)}, ${AppTheme.timeLabel(context, first)}';
    }
    final screen = Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edit tugas' : 'Tugas baru')),
      body: SafeArea(
          child: Form(
              key: _formKey,
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  _field('Judul tugas', _titleController),
                  const SizedBox(height: 18),
                  LayoutBuilder(builder: (context, box) {
                    final dueTile = _scheduleTile(
                        'Tenggat',
                        '$day, $time',
                        Icons.event_outlined,
                        colors.surfaceContainerHigh,
                        _pickDateTime);
                    final alarmTile = _scheduleTile(
                        'Pengingat',
                        _reminder.label,
                        Icons.notifications_active_outlined,
                        colors.primaryContainer, () async {
                      final choice = await showReminderPicker(
                          context, _reminder, _selectedDeadline);
                      if (choice != null && mounted) {
                        setState(() => _reminder = choice);
                      }
                    });
                    if (box.maxWidth < 300 ||
                        MediaQuery.textScalerOf(context).scale(16) > 22) {
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            dueTile,
                            const SizedBox(height: 8),
                            alarmTile
                          ]);
                    }
                    return IntrinsicHeight(
                        child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                          Expanded(child: dueTile),
                          const SizedBox(width: 8),
                          Expanded(child: alarmTile)
                        ]));
                  }),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.schedule_rounded,
                        size: 17, color: colors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(preview,
                            style: Theme.of(context).textTheme.bodySmall))
                  ]),
                  const SizedBox(height: 20),
                  _field('Mata kuliah', _courseController),
                  const SizedBox(height: 16),
                  _field('Jenis tugas', _taskTypeController),
                  const SizedBox(height: 16),
                  _field('Catatan (opsional)', _descController, optional: true),
                  const SizedBox(height: 24),
                  FilledButton(
                      onPressed: _saving ? null : _saveTask,
                      child: Text(_saving
                          ? 'Menyimpan…'
                          : editing
                              ? 'Simpan Perubahan'
                              : 'Buat Tugas')),
                ],
              ))),
    );
    return PopScope(
        canPop: !_saving,
        child: AbsorbPointer(absorbing: _saving, child: screen));
  }
}
