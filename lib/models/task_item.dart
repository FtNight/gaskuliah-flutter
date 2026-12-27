class TaskItem {
  final int? id;
  final String title;
  final String? description;
  final DateTime dueDate;
  final String priority;
  final bool isCompleted;
  final int? courseId;
  final String? courseName;

  const TaskItem({
    this.id,
    required this.title,
    this.description,
    required this.dueDate,
    this.priority = 'Sedang',
    this.isCompleted = false,
    this.courseId,
    this.courseName,
  });

  static const List<String> priorities = ['Tinggi', 'Sedang', 'Rendah'];

  int get priorityRank {
    switch (priority) {
      case 'Tinggi':
        return 0;
      case 'Sedang':
        return 1;
      case 'Rendah':
        return 2;
      default:
        return 3;
    }
  }

  bool get isOverdue => !isCompleted && dueDate.isBefore(DateTime.now());

  bool get isDueToday {
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }

  String get countdownLabel {
    if (isCompleted) return 'Selesai';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final diffDays = dueDay.difference(today).inDays;

    if (diffDays > 1) return '$diffDays hari lagi';
    if (diffDays == 1) return 'Besok';
    if (diffDays == 0) {
      return isOverdue ? 'Lewat jam hari ini' : 'Hari ini';
    }
    if (diffDays == -1) return 'Terlambat 1 hari';
    return 'Terlambat ${diffDays.abs()} hari';
  }

  static int compareByUrgency(TaskItem a, TaskItem b) {
    if (a.isCompleted != b.isCompleted) {
      return a.isCompleted ? 1 : -1;
    }
    final dateCompare = a.dueDate.compareTo(b.dueDate);
    if (dateCompare != 0) return dateCompare;

    final priorityCompare = a.priorityRank.compareTo(b.priorityRank);
    if (priorityCompare != 0) return priorityCompare;

    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'title': title,
      'description': description,
      'due_date': dueDate.toIso8601String(),
      'priority': priority,
      'is_completed': isCompleted ? 1 : 0,
      'course_id': courseId,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  factory TaskItem.fromMap(Map<String, dynamic> map) {
    return TaskItem(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String?,
      dueDate: DateTime.parse(map['due_date'] as String),
      priority: (map['priority'] as String?) ?? 'Sedang',
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      courseId: map['course_id'] as int?,
      courseName: map['course_name'] as String?,
    );
  }

  TaskItem copyWith({
    int? id,
    String? title,
    String? description,
    bool clearDescription = false,
    DateTime? dueDate,
    String? priority,
    bool? isCompleted,
    int? courseId,
    String? courseName,
    bool clearCourse = false,
  }) {
    return TaskItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: clearDescription ? null : (description ?? this.description),
      dueDate: dueDate ?? this.dueDate,
      priority: priority ?? this.priority,
      isCompleted: isCompleted ?? this.isCompleted,
      courseId: clearCourse ? null : (courseId ?? this.courseId),
      courseName: clearCourse ? null : (courseName ?? this.courseName),
    );
  }
}
