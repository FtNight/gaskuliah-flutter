import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/course.dart';
import '../models/task_item.dart';
import 'schedule_json_service.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  static const String _databaseName = 'gaskuliah.db';
  static const int _databaseVersion = 2;

  static const String coursesTable = 'courses';
  static const String tasksTable = 'tasks';
  static const String settingsTable = 'settings';
  static const String remindersEnabledKey = 'reminders_enabled';

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = join(dbPath, _databaseName);

    return openDatabase(
      fullPath,
      version: _databaseVersion,
      onConfigure: (db) async {
        // Wajib diaktifkan agar relasi FOREIGN KEY dan ON DELETE SET NULL berjalan.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $coursesTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            day TEXT NOT NULL,
            start_time TEXT NOT NULL,
            end_time TEXT NOT NULL,
            name TEXT NOT NULL,
            room TEXT NOT NULL,
            lecturer TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE $tasksTable (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT,
            due_date TEXT NOT NULL,
            priority TEXT NOT NULL DEFAULT 'Sedang',
            is_completed INTEGER NOT NULL DEFAULT 0,
            course_id INTEGER,
            FOREIGN KEY (course_id) REFERENCES $coursesTable (id) ON DELETE SET NULL
          )
        ''');

        await db.execute(
          'CREATE INDEX idx_tasks_course_id ON $tasksTable (course_id)',
        );
        await db.execute(
          'CREATE INDEX idx_tasks_due_date ON $tasksTable (due_date)',
        );

        await _createSettingsTable(db);

        // Seed 10 mata kuliah Semester Ganjil Kelas A hanya saat DB pertama kali dibuat.
        await _seedInitialCourses(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createSettingsTable(db);
        }
      },
    );
  }

  Future<void> _createSettingsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $settingsTable (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    await db.insert(
      settingsTable,
      {'key': remindersEnabledKey, 'value': '1'},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  static const List<Course> initialCourses = [
    Course(
      day: 'Senin',
      startTime: '09:30',
      endTime: '11:10',
      name: 'Pemrograman Berbasis Mobile',
      room: 'L.02.01',
      lecturer: 'Cucut Hariz Pratomo S.Kom., M.Kom',
    ),
    Course(
      day: 'Senin',
      startTime: '11:10',
      endTime: '13:20',
      name: 'Praktikum Pemrograman Berbasis Mobile',
      room: 'LAB KOM',
      lecturer: 'Cucut Hariz Pratomo S.Kom., M.Kom',
    ),
    Course(
      day: 'Selasa',
      startTime: '07:00',
      endTime: '09:30',
      name: 'Keamanan Komputer',
      room: 'L.01.02',
      lecturer: 'Rauhulloh Ayatulloh Khomeini Noor Bintang S.Kom., M.Kom.',
    ),
    Course(
      day: 'Selasa',
      startTime: '12:30',
      endTime: '14:10',
      name: 'Parallel and Distributed Computing',
      room: 'L.01.02',
      lecturer: 'Wakhid Kurniawan S.Kom., M.Kom.',
    ),
    Course(
      day: 'Rabu',
      startTime: '07:00',
      endTime: '08:40',
      name: 'Pemrograman Berbasis Framework',
      room: 'L.02.01',
      lecturer: 'Wakhid Kurniawan S.Kom., M.Kom.',
    ),
    Course(
      day: 'Rabu',
      startTime: '08:40',
      endTime: '10:20',
      name: 'Etika Profesi',
      room: 'L.01.01',
      lecturer: 'Novi Tristanti S.Kom., M.Kom.',
    ),
    Course(
      day: 'Rabu',
      startTime: '10:20',
      endTime: '12:00',
      name: 'Business Intelligence',
      room: 'L.01.01',
      lecturer: 'Novi Tristanti S.Kom., M.Kom.',
    ),
    Course(
      day: 'Jumat',
      startTime: '08:00',
      endTime: '09:20',
      name: 'Technopreneurship',
      room: 'L.01.01',
      lecturer: 'Novi Tristanti S.Kom., M.Kom.',
    ),
    Course(
      day: 'Sabtu',
      startTime: '07:00',
      endTime: '09:30',
      name: 'Data Mining',
      room: 'L.01.01',
      lecturer: 'Nova Tri Romadloni S.Kom., M.Kom.',
    ),
    Course(
      day: 'Sabtu',
      startTime: '09:30',
      endTime: '11:10',
      name: 'Kecerdasan Buatan',
      room: 'L.01.01',
      lecturer: 'Nova Tri Romadloni S.Kom., M.Kom.',
    ),
  ];

  Future<void> _seedInitialCourses(Database db) async {
    final batch = db.batch();
    for (final course in initialCourses) {
      batch.insert(coursesTable, course.toMap());
    }
    await batch.commit(noResult: true);
  }

  // ---- Courses CRUD ----

  Future<List<Course>> getCourses() async {
    final db = await database;
    final rows = await db.query(coursesTable);
    final courses = rows.map(Course.fromMap).toList()
      ..sort(Course.compareBySchedule);
    return courses;
  }

  Future<int> insertCourse(Course course) async {
    final db = await database;
    return db.insert(coursesTable, course.toMap());
  }

  Future<int> updateCourse(Course course) async {
    final db = await database;
    return db.update(
      coursesTable,
      course.toMap(),
      where: 'id = ?',
      whereArgs: [course.id],
    );
  }

  Future<int> deleteCourse(int id) async {
    final db = await database;
    return db.delete(
      coursesTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<({int added, int skipped})> appendCourses(
    List<Course> incoming,
  ) async {
    final db = await database;
    return db.transaction((txn) async {
      final existingRows = await txn.query(coursesTable);
      final existingKeys = existingRows
          .map(Course.fromMap)
          .map(ScheduleJsonService.duplicateKey)
          .toSet();

      var added = 0;
      var skipped = 0;

      for (final course in incoming) {
        final key = ScheduleJsonService.duplicateKey(course);
        if (existingKeys.add(key)) {
          final map = course.toMap()..remove('id');
          await txn.insert(coursesTable, map);
          added++;
        } else {
          skipped++;
        }
      }
      return (added: added, skipped: skipped);
    });
  }

  Future<int> replaceAllCourses(List<Course> incoming) async {
    final db = await database;
    return db.transaction((txn) async {
      // Karena PRAGMA foreign_keys = ON, tugas terkait otomatis memiliki course_id = NULL.
      await txn.delete(coursesTable);
      final batch = txn.batch();
      for (final course in incoming) {
        final map = course.toMap()..remove('id');
        batch.insert(coursesTable, map);
      }
      await batch.commit(noResult: true);
      return incoming.length;
    });
  }

  // ---- Tasks CRUD ----

  Future<List<TaskItem>> getTasks() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        t.id,
        t.title,
        t.description,
        t.due_date,
        t.priority,
        t.is_completed,
        t.course_id,
        c.name AS course_name
      FROM $tasksTable t
      LEFT JOIN $coursesTable c ON t.course_id = c.id
      ORDER BY t.is_completed ASC, t.due_date ASC
    ''');
    final tasks = rows.map(TaskItem.fromMap).toList()
      ..sort(TaskItem.compareByUrgency);
    return tasks;
  }

  Future<int> insertTask(TaskItem task) async {
    final db = await database;
    return db.insert(tasksTable, task.toMap());
  }

  Future<int> updateTask(TaskItem task) async {
    final db = await database;
    return db.update(
      tasksTable,
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  Future<int> toggleTaskCompleted(int id, bool isCompleted) async {
    final db = await database;
    return db.update(
      tasksTable,
      {'is_completed': isCompleted ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteTask(int id) async {
    final db = await database;
    return db.delete(
      tasksTable,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ---- Settings ----

  Future<bool> getRemindersEnabled() async {
    final db = await database;
    final rows = await db.query(
      settingsTable,
      where: 'key = ?',
      whereArgs: [remindersEnabledKey],
      limit: 1,
    );
    if (rows.isEmpty) return true;
    return rows.first['value'] == '1';
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    final db = await database;
    await db.insert(
      settingsTable,
      {'key': remindersEnabledKey, 'value': enabled ? '1' : '0'},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
