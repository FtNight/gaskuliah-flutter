class Course {
  final int? id;
  final String day;
  final String startTime;
  final String endTime;
  final String name;
  final String room;
  final String lecturer;

  const Course({
    this.id,
    required this.day,
    required this.startTime,
    required this.endTime,
    required this.name,
    required this.room,
    required this.lecturer,
  });

  static const List<String> dayOrder = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static String dayFromDateTime(DateTime date) {
    final index = (date.weekday - 1).clamp(0, dayOrder.length - 1);
    return dayOrder[index];
  }

  static int compareBySchedule(Course a, Course b) {
    final dayCompare = a.dayIndex.compareTo(b.dayIndex);
    if (dayCompare != 0) return dayCompare;

    final startCompare = a.startTime.compareTo(b.startTime);
    if (startCompare != 0) return startCompare;

    final endCompare = a.endTime.compareTo(b.endTime);
    if (endCompare != 0) return endCompare;

    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  int get dayIndex {
    final idx = dayOrder.indexOf(day);
    return idx == -1 ? 99 : idx;
  }

  String get timeRange => '$startTime–$endTime';

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'day': day,
      'start_time': startTime,
      'end_time': endTime,
      'name': name,
      'room': room,
      'lecturer': lecturer,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }

  factory Course.fromMap(Map<String, dynamic> map) {
    return Course(
      id: map['id'] as int?,
      day: map['day'] as String,
      startTime: map['start_time'] as String,
      endTime: map['end_time'] as String,
      name: map['name'] as String,
      room: map['room'] as String,
      lecturer: map['lecturer'] as String,
    );
  }

  Course copyWith({
    int? id,
    String? day,
    String? startTime,
    String? endTime,
    String? name,
    String? room,
    String? lecturer,
  }) {
    return Course(
      id: id ?? this.id,
      day: day ?? this.day,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      name: name ?? this.name,
      room: room ?? this.room,
      lecturer: lecturer ?? this.lecturer,
    );
  }
}
