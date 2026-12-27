import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaskuliah/main.dart';
import 'package:gaskuliah/models/course.dart';
import 'package:gaskuliah/models/task_item.dart';
import 'package:gaskuliah/providers/task_provider.dart';
import 'package:gaskuliah/services/database_service.dart';
import 'package:gaskuliah/services/notification_service.dart';
import 'package:gaskuliah/services/schedule_json_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite/sqflite.dart';
import 'package:timezone/timezone.dart' as tz;

class _FakeDatabaseService implements DatabaseService {
  _FakeDatabaseService({List<Course>? seedCourses, List<TaskItem>? seedTasks}) {
    for (final c in seedCourses ?? DatabaseService.initialCourses) {
      _courses.add(c.copyWith(id: _nextCourseId++));
    }
    for (final t in seedTasks ?? const <TaskItem>[]) {
      _tasks.add(t.copyWith(id: _nextTaskId++));
    }
  }

  final List<Course> _courses = [];
  final List<TaskItem> _tasks = [];
  bool _remindersEnabled = true;
  int _nextCourseId = 1;
  int _nextTaskId = 1;

  @override
  Future<Database> get database => throw UnimplementedError();

  @override
  Future<List<Course>> getCourses() async {
    final copy = List<Course>.from(_courses)..sort(Course.compareBySchedule);
    return copy;
  }

  @override
  Future<int> insertCourse(Course course) async {
    final id = _nextCourseId++;
    _courses.add(course.copyWith(id: id));
    return id;
  }

  @override
  Future<int> updateCourse(Course course) async {
    final index = _courses.indexWhere((c) => c.id == course.id);
    if (index == -1) return 0;
    _courses[index] = course;
    return 1;
  }

  @override
  Future<int> deleteCourse(int id) async {
    _courses.removeWhere((c) => c.id == id);
    // Simulasi perilaku ON DELETE SET NULL pada tabel tasks.
    for (var i = 0; i < _tasks.length; i++) {
      if (_tasks[i].courseId == id) {
        _tasks[i] = _tasks[i].copyWith(clearCourse: true);
      }
    }
    return 1;
  }

  @override
  Future<({int added, int skipped})> appendCourses(
    List<Course> incoming,
  ) async {
    final existingKeys =
        _courses.map(ScheduleJsonService.duplicateKey).toSet();
    var added = 0;
    var skipped = 0;
    for (final course in incoming) {
      final key = ScheduleJsonService.duplicateKey(course);
      if (existingKeys.add(key)) {
        _courses.add(course.copyWith(id: _nextCourseId++));
        added++;
      } else {
        skipped++;
      }
    }
    return (added: added, skipped: skipped);
  }

  @override
  Future<int> replaceAllCourses(List<Course> incoming) async {
    _courses.clear();
    for (var i = 0; i < _tasks.length; i++) {
      _tasks[i] = _tasks[i].copyWith(clearCourse: true);
    }
    for (final course in incoming) {
      _courses.add(course.copyWith(id: _nextCourseId++));
    }
    return incoming.length;
  }

  @override
  Future<List<TaskItem>> getTasks() async {
    final enriched = _tasks.map((task) {
      if (task.courseId == null) {
        return task.copyWith(clearCourse: true);
      }
      final course = _courses.where((c) => c.id == task.courseId).firstOrNull;
      return course == null
          ? task.copyWith(clearCourse: true)
          : task.copyWith(courseName: course.name);
    }).toList()
      ..sort(TaskItem.compareByUrgency);
    return enriched;
  }

  @override
  Future<int> insertTask(TaskItem task) async {
    final id = _nextTaskId++;
    _tasks.add(task.copyWith(id: id));
    return id;
  }

  @override
  Future<int> updateTask(TaskItem task) async {
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index == -1) return 0;
    _tasks[index] = task;
    return 1;
  }

  @override
  Future<int> toggleTaskCompleted(int id, bool isCompleted) async {
    final index = _tasks.indexWhere((t) => t.id == id);
    if (index == -1) return 0;
    _tasks[index] = _tasks[index].copyWith(isCompleted: isCompleted);
    return 1;
  }

  @override
  Future<int> deleteTask(int id) async {
    _tasks.removeWhere((t) => t.id == id);
    return 1;
  }

  @override
  Future<bool> getRemindersEnabled() async => _remindersEnabled;

  @override
  Future<void> setRemindersEnabled(bool enabled) async {
    _remindersEnabled = enabled;
  }

  @override
  Future<void> close() async {}
}

class _FakeNotificationService implements NotificationService {
  final Set<int> scheduledTaskIds = <int>{};
  final List<int> cancelledTaskIds = <int>[];
  int cancelAllCount = 0;
  int rescheduleCount = 0;

  @override
  void ensureTimeZoneInitialized() =>
      NotificationService.instance.ensureTimeZoneInitialized();

  @override
  tz.Location get wibLocation => NotificationService.instance.wibLocation;

  @override
  ReminderTimes computeReminderTimes(DateTime dueDate, {DateTime? now}) =>
      NotificationService.instance.computeReminderTimes(dueDate, now: now);

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleTaskReminders(
    TaskItem task, {
    required bool enabled,
  }) async {
    final id = task.id;
    if (id == null) return;
    if (!enabled || task.isCompleted) {
      scheduledTaskIds.remove(id);
      cancelledTaskIds.add(id);
      return;
    }
    scheduledTaskIds.add(id);
  }

  @override
  Future<void> cancelTaskReminders(int taskId) async {
    scheduledTaskIds.remove(taskId);
    cancelledTaskIds.add(taskId);
  }

  @override
  Future<void> cancelAllReminders() async {
    scheduledTaskIds.clear();
    cancelAllCount++;
  }

  @override
  Future<void> rescheduleAllPending(
    List<TaskItem> tasks, {
    required bool enabled,
  }) async {
    rescheduleCount++;
    scheduledTaskIds.clear();
    if (!enabled) return;
    for (final task in tasks) {
      if (!task.isCompleted && task.id != null) {
        scheduledTaskIds.add(task.id!);
      }
    }
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  test('Seed initial courses contains exactly 10 Semester Ganjil Kelas A courses', () {
    const courses = DatabaseService.initialCourses;
    expect(courses.length, 10);
    expect(courses.first.day, 'Senin');
    expect(courses.first.timeRange, '09:30–11:10');
    expect(courses.first.name, 'Pemrograman Berbasis Mobile');
    expect(courses.first.room, 'L.02.01');
    expect(courses.first.lecturer, 'Cucut Hariz Pratomo S.Kom., M.Kom');

    expect(courses.last.day, 'Sabtu');
    expect(courses.last.timeRange, '09:30–11:10');
    expect(courses.last.name, 'Kecerdasan Buatan');
    expect(courses.last.room, 'L.01.01');
    expect(courses.last.lecturer, 'Nova Tri Romadloni S.Kom., M.Kom.');
  });

  test('Deleting a course sets related task course_id to null (ON DELETE SET NULL)', () async {
    final fakeDb = _FakeDatabaseService(
      seedTasks: [
        TaskItem(
          title: 'Laporan Praktikum Mobile',
          dueDate: DateTime.now().add(const Duration(days: 2)),
          priority: 'Tinggi',
          courseId: 1,
        ),
      ],
    );

    var tasks = await fakeDb.getTasks();
    expect(tasks.single.courseId, 1);
    expect(tasks.single.courseName, 'Pemrograman Berbasis Mobile');

    await fakeDb.deleteCourse(1);
    tasks = await fakeDb.getTasks();
    expect(tasks.single.courseId, isNull);
    expect(tasks.single.courseName, isNull);
  });

  test('TaskItem countdownLabel formats upcoming, overdue, and completed states', () {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 12, 0);
    final inThreeDays = DateTime(now.year, now.month, now.day + 3, 12, 0);
    final yesterday = DateTime(now.year, now.month, now.day - 1, 12, 0);

    expect(
      TaskItem(title: 'A', dueDate: tomorrow).countdownLabel,
      'Besok',
    );
    expect(
      TaskItem(title: 'B', dueDate: inThreeDays).countdownLabel,
      '3 hari lagi',
    );
    expect(
      TaskItem(title: 'C', dueDate: yesterday).countdownLabel,
      'Terlambat 1 hari',
    );
    expect(
      TaskItem(title: 'D', dueDate: yesterday, isCompleted: true).countdownLabel,
      'Selesai',
    );
  });

  testWidgets('GasKuliah renders branding, 10 seeded courses, and tabs', (
    WidgetTester tester,
  ) async {
    final now = DateTime.now();
    final fakeDb = _FakeDatabaseService(
      seedTasks: [
        TaskItem(
          title: 'Resume Etika Profesi',
          dueDate: DateTime(now.year, now.month, now.day + 1, 12, 0),
          priority: 'Tinggi',
          courseId: 6,
        ),
        TaskItem(
          title: 'Kuis Data Mining',
          dueDate: DateTime(now.year, now.month, now.day + 4, 12, 0),
          priority: 'Rendah',
          courseId: 9,
        ),
      ],
    );

    final fakeNotifications = _FakeNotificationService();
    await tester.pumpWidget(
      GasKuliahApp(
        databaseService: fakeDb,
        notificationService: fakeNotifications,
      ),
    );
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.title, 'GasKuliah');
    expect(find.text('GasKuliah'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('3 Deadline Terdekat'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('3 Deadline Terdekat'), findsOneWidget);

    await tester.tap(find.text('Jadwal'));
    await tester.pumpAndSettle();
    expect(find.text('Senin'), findsWidgets);
    expect(find.text('Selasa'), findsWidgets);
    expect(find.text('Rabu'), findsWidgets);
    expect(find.text('Kamis'), findsWidgets);
    expect(find.text('Jumat'), findsWidgets);
    expect(find.text('Sabtu'), findsWidgets);
    expect(find.text('Export JSON'), findsOneWidget);
    expect(find.text('Import JSON'), findsOneWidget);
    expect(find.text('Pemrograman Berbasis Mobile'), findsOneWidget);

    await tester.tap(find.text('Tugas'));
    await tester.pumpAndSettle();
    expect(find.text('Resume Etika Profesi'), findsOneWidget);
    expect(find.text('Kuis Data Mining'), findsOneWidget);
    expect(find.text('Besok'), findsOneWidget);
    expect(find.text('4 hari lagi'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Tinggi'));
    await tester.pumpAndSettle();
    expect(find.text('Resume Etika Profesi'), findsOneWidget);
    expect(find.text('Kuis Data Mining'), findsNothing);

    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.text('Pengingat Deadline Tugas'), findsOneWidget);
    expect(find.textContaining('Asia/Jakarta'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(fakeNotifications.cancelAllCount, 1);
  });

  test('ScheduleJsonService encodes required metadata and courses array', () {
    final timestamp = DateTime(2026, 12, 27, 15, 45);
    final raw = ScheduleJsonService.encodeScheduleJson(
      DatabaseService.initialCourses,
      exportedAt: timestamp,
    );
    final decoded = jsonDecode(raw) as Map<String, dynamic>;

    expect(decoded['app'], 'GasKuliah');
    expect(decoded['semester'], 'Ganjil');
    expect(decoded['class'], 'A');
    expect(decoded['exported_at'], timestamp.toIso8601String());

    final courses = decoded['courses'] as List<dynamic>;
    expect(courses.length, 10);
    final first = courses.first as Map<String, dynamic>;
    expect(first.keys, containsAll(['day', 'start_time', 'end_time', 'name', 'room', 'lecturer']));
  });

  test('ScheduleJsonService validates required fields and deduplicates entries', () {
    final validRaw = jsonEncode({
      'app': 'GasKuliah',
      'semester': 'Ganjil',
      'class': 'A',
      'courses': [
        {
          'day': 'senin',
          'start_time': '09:30',
          'end_time': '11:10',
          'name': 'Pemrograman Berbasis Mobile',
          'room': 'L.02.01',
          'lecturer': 'Dosen A',
        },
        {
          'day': 'Senin',
          'start_time': '09:30',
          'end_time': '11:10',
          'name': 'pemrograman berbasis mobile',
        },
      ],
    });

    final payload = ScheduleJsonService.parseAndValidateScheduleJson(validRaw);
    expect(payload.courses.length, 1);
    expect(payload.skippedInternalDuplicates, 1);
    expect(payload.courses.single.day, 'Senin');
    expect(payload.courses.single.room, 'L.02.01');

    final missingNameRaw = jsonEncode({
      'courses': [
        {
          'day': 'Senin',
          'start_time': '09:30',
          'end_time': '11:10',
        },
      ],
    });
    expect(
      () => ScheduleJsonService.parseAndValidateScheduleJson(missingNameRaw),
      throwsA(isA<FormatException>()),
    );

    final invalidTimeRaw = jsonEncode({
      'courses': [
        {
          'day': 'Senin',
          'start_time': '11:10',
          'end_time': '09:30',
          'name': 'Matkul Salah Jam',
        },
      ],
    });
    expect(
      () => ScheduleJsonService.parseAndValidateScheduleJson(invalidTimeRaw),
      throwsA(isA<FormatException>()),
    );
  });

  test('appendCourses skips duplicates and replaceAllCourses clears course_id on tasks', () async {
    final fakeDb = _FakeDatabaseService(
      seedTasks: [
        TaskItem(
          title: 'Tugas Mobile',
          dueDate: DateTime.now().add(const Duration(days: 2)),
          courseId: 1,
        ),
      ],
    );

    final appendResult = await fakeDb.appendCourses([
      DatabaseService.initialCourses.first, // duplikat
      const Course(
        day: 'Kamis',
        startTime: '08:00',
        endTime: '09:40',
        name: 'Basis Data Lanjut',
        room: 'L.02.03',
        lecturer: 'Dosen Baru',
      ),
    ]);
    expect(appendResult.added, 1);
    expect(appendResult.skipped, 1);
    expect((await fakeDb.getCourses()).length, 11);

    final replacedCount = await fakeDb.replaceAllCourses([
      const Course(
        day: 'Kamis',
        startTime: '10:00',
        endTime: '11:40',
        name: 'Grafika Komputer',
        room: 'LAB 2',
        lecturer: 'Dosen C',
      ),
    ]);
    expect(replacedCount, 1);
    expect((await fakeDb.getCourses()).length, 1);
    expect((await fakeDb.getTasks()).single.courseId, isNull);
  });

  test('NotificationService computes H-1 and 1h reminders in WIB (Asia/Jakarta)', () {
    final now = DateTime(2026, 12, 27, 10, 0);
    final futureDue = DateTime(2026, 12, 29, 15, 0);
    final reminders = NotificationService.instance.computeReminderTimes(
      futureDue,
      now: now,
    );

    expect(reminders.deadlineWib.location.name, 'Asia/Jakarta');
    expect(reminders.deadlineWib.timeZoneOffset, const Duration(hours: 7));
    expect(reminders.hMinusOne?.day, 28);
    expect(reminders.hMinusOne?.hour, 15);
    expect(reminders.oneHourBefore?.day, 29);
    expect(reminders.oneHourBefore?.hour, 14);

    // Jika deadline 5 jam dari sekarang, H-1 sudah lewat sehingga null.
    final soonDue = DateTime(2026, 12, 27, 15, 0);
    final soonReminders = NotificationService.instance.computeReminderTimes(
      soonDue,
      now: now,
    );
    expect(soonReminders.hMinusOne, isNull);
    expect(soonReminders.oneHourBefore?.hour, 14);
  });

  test('TaskProvider schedules, cancels on complete/delete, and respects toggle', () async {
    final fakeDb = _FakeDatabaseService();
    final fakeNotif = _FakeNotificationService();
    final provider = TaskProvider(
      databaseService: fakeDb,
      notificationService: fakeNotif,
    );
    await provider.loadTasks();

    await provider.addTask(
      TaskItem(
        title: 'Tugas AI',
        dueDate: DateTime.now().add(const Duration(days: 3)),
        priority: 'Tinggi',
      ),
    );
    final added = provider.tasks.single;
    expect(fakeNotif.scheduledTaskIds, contains(added.id));

    await provider.toggleTaskCompleted(added);
    expect(fakeNotif.scheduledTaskIds, isNot(contains(added.id)));

    await provider.toggleTaskCompleted(provider.tasks.single);
    expect(fakeNotif.scheduledTaskIds, contains(added.id));

    await provider.setRemindersEnabled(false);
    expect(provider.remindersEnabled, isFalse);
    expect(fakeNotif.cancelAllCount, 1);

    await provider.setRemindersEnabled(true);
    expect(provider.remindersEnabled, isTrue);
    expect(fakeNotif.rescheduleCount, 1);
    expect(fakeNotif.scheduledTaskIds, contains(added.id));

    await provider.deleteTask(added.id!);
    expect(fakeNotif.scheduledTaskIds, isNot(contains(added.id)));
  });
}
