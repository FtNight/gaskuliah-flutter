import 'package:flutter/foundation.dart';

import '../models/course.dart';
import '../services/database_service.dart';

class CourseProvider extends ChangeNotifier {
  CourseProvider({DatabaseService? databaseService})
      : _db = databaseService ?? DatabaseService.instance;

  final DatabaseService _db;

  List<Course> _courses = [];
  String _selectedDay = 'Semua';
  bool _isLoading = false;
  String? _errorMessage;

  List<Course> get courses => List.unmodifiable(_courses);
  String get selectedDay => _selectedDay;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<Course> get filteredCourses {
    if (_selectedDay == 'Semua') {
      return courses;
    }
    return _courses
        .where((course) => course.day == _selectedDay)
        .toList(growable: false);
  }

  List<Course> get todayCourses {
    final todayName = Course.dayFromDateTime(DateTime.now());
    return _courses
        .where((course) => course.day == todayName)
        .toList(growable: false);
  }

  String get todayName => Course.dayFromDateTime(DateTime.now());

  /// Mengembalikan `(dayName, courses)` untuk hari terdekat setelah hari ini
  /// yang memiliki jadwal kuliah (berguna saat hari ini libur/kosong).
  ({String day, List<Course> courses})? get nextScheduledDay {
    if (_courses.isEmpty) return null;
    final todayIndex = Course.dayOrder.indexOf(todayName);
    if (todayIndex == -1) return null;

    for (var offset = 1; offset <= Course.dayOrder.length; offset++) {
      final candidateDay =
          Course.dayOrder[(todayIndex + offset) % Course.dayOrder.length];
      final dayCourses = _courses
          .where((course) => course.day == candidateDay)
          .toList(growable: false);
      if (dayCourses.isNotEmpty) {
        return (day: candidateDay, courses: dayCourses);
      }
    }
    return null;
  }

  List<Course> coursesForDay(String day) {
    return _courses
        .where((course) => course.day == day)
        .toList(growable: false);
  }

  Map<String, List<Course>> get groupedFilteredCourses {
    final map = <String, List<Course>>{};
    for (final course in filteredCourses) {
      map.putIfAbsent(course.day, () => []).add(course);
    }
    final sortedKeys = map.keys.toList()
      ..sort(
        (a, b) => Course.dayOrder
            .indexOf(a)
            .compareTo(Course.dayOrder.indexOf(b)),
      );
    return {for (final key in sortedKeys) key: map[key]!};
  }

  Future<void> loadCourses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _courses = await _db.getCourses();
    } catch (e) {
      _errorMessage = 'Gagal memuat jadwal mata kuliah: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSelectedDay(String day) {
    if (_selectedDay == day) return;
    _selectedDay = day;
    notifyListeners();
  }

  Future<void> addCourse(Course course) async {
    _errorMessage = null;
    try {
      await _db.insertCourse(course);
      _courses = await _db.getCourses();
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal menambahkan mata kuliah: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateCourse(Course course) async {
    _errorMessage = null;
    try {
      await _db.updateCourse(course);
      _courses = await _db.getCourses();
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal memperbarui mata kuliah: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteCourse(int id) async {
    _errorMessage = null;
    try {
      await _db.deleteCourse(id);
      _courses = await _db.getCourses();
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal menghapus mata kuliah: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<({int added, int skipped})> appendCourses(
    List<Course> incoming,
  ) async {
    _errorMessage = null;
    try {
      final result = await _db.appendCourses(incoming);
      _courses = await _db.getCourses();
      notifyListeners();
      return result;
    } catch (e) {
      _errorMessage = 'Gagal menggabungkan jadwal: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<int> replaceCourses(List<Course> incoming) async {
    _errorMessage = null;
    try {
      final count = await _db.replaceAllCourses(incoming);
      _courses = await _db.getCourses();
      notifyListeners();
      return count;
    } catch (e) {
      _errorMessage = 'Gagal menimpa jadwal: $e';
      notifyListeners();
      rethrow;
    }
  }

  Course? findById(int? id) {
    if (id == null) return null;
    for (final course in _courses) {
      if (course.id == id) return course;
    }
    return null;
  }
}
