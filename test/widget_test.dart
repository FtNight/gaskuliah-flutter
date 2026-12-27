import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gaskuliah/main.dart';
import 'package:gaskuliah/models/course.dart';
import 'package:gaskuliah/models/task_item.dart';
import 'package:gaskuliah/services/database_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite/sqflite.dart';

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
  Future<void> close() async {}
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

    await tester.pumpWidget(GasKuliahApp(databaseService: fakeDb));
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
  });
}
