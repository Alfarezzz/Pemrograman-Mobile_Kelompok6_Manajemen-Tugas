enum TaskReminder {
  automatic('Otomatis'),
  quarterHour('15 menit sebelum tenggat'),
  atDeadline('Saat tenggat'),
  off('Tanpa pengingat');

  const TaskReminder(this.label);
  final String label;
}

class Task {
  final String id;
  final String title;
  final String? description;
  final String course;
  final String taskType;
  final DateTime deadline;
  final bool isCompleted;
  final TaskReminder reminder;

  Task({
    required this.id,
    required this.title,
    this.description,
    required this.course,
    required this.taskType,
    required this.deadline,
    this.isCompleted = false,
    this.reminder = TaskReminder.automatic,
  });

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        course: json['course'] as String,
        taskType: json['taskType'] as String,
        deadline: DateTime.parse(json['deadline'] as String).toLocal(),
        isCompleted: json['isCompleted'] as bool,
        reminder: TaskReminder.values.firstWhere(
            (r) => r.name == json['reminder'],
            orElse: () => TaskReminder.automatic),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'course': course,
        'taskType': taskType,
        'deadline': deadline.toUtc().toIso8601String(),
        'isCompleted': isCompleted,
        'reminder': reminder.name,
      };

  Task copyWith({
    String? id,
    String? title,
    String? description,
    String? course,
    String? taskType,
    DateTime? deadline,
    bool? isCompleted,
    TaskReminder? reminder,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      course: course ?? this.course,
      taskType: taskType ?? this.taskType,
      deadline: deadline ?? this.deadline,
      isCompleted: isCompleted ?? this.isCompleted,
      reminder: reminder ?? this.reminder,
    );
  }
}
