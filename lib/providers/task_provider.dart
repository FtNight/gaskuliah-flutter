import 'package:flutter/foundation.dart';

import '../models/task_item.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';

enum TaskStatusFilter { all, pending, completed }

class TaskProvider extends ChangeNotifier {
  TaskProvider({
    DatabaseService? databaseService,
    NotificationService? notificationService,
  })  : _db = databaseService ?? DatabaseService.instance,
        _notifications = notificationService ?? NotificationService.instance;

  final DatabaseService _db;
  final NotificationService _notifications;

  /// Sentinel value pada filter mata kuliah untuk menampilkan tugas tanpa mata kuliah (`course_id IS NULL`).
  static const int unassignedCourseFilter = -1;

  List<TaskItem> _tasks = [];
  TaskStatusFilter _statusFilter = TaskStatusFilter.all;
  String? _selectedPriority;
  int? _selectedCourseId;
  bool _remindersEnabled = true;
  bool _isLoading = false;
  String? _errorMessage;

  List<TaskItem> get tasks => List.unmodifiable(_tasks);
  TaskStatusFilter get statusFilter => _statusFilter;
  String? get selectedPriority => _selectedPriority;
  int? get selectedCourseId => _selectedCourseId;
  bool get remindersEnabled => _remindersEnabled;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<TaskItem> get filteredTasks {
    return _tasks.where((task) {
      final matchesStatus = switch (_statusFilter) {
        TaskStatusFilter.all => true,
        TaskStatusFilter.pending => !task.isCompleted,
        TaskStatusFilter.completed => task.isCompleted,
      };

      final matchesPriority =
          _selectedPriority == null || task.priority == _selectedPriority;

      final matchesCourse = switch (_selectedCourseId) {
        null => true,
        unassignedCourseFilter => task.courseId == null,
        _ => task.courseId == _selectedCourseId,
      };

      return matchesStatus && matchesPriority && matchesCourse;
    }).toList(growable: false);
  }

  List<TaskItem> get upcomingTasks {
    final pending = _tasks.where((t) => !t.isCompleted).toList()
      ..sort(TaskItem.compareByUrgency);
    return pending.take(3).toList(growable: false);
  }

  int get pendingCount => _tasks.where((t) => !t.isCompleted).length;

  int get completedCount => _tasks.where((t) => t.isCompleted).length;

  int get overdueCount => _tasks.where((t) => t.isOverdue).length;

  Future<void> loadTasks() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _tasks = await _db.getTasks();
      _remindersEnabled = await _db.getRemindersEnabled();
    } catch (e) {
      _errorMessage = 'Gagal memuat daftar tugas: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setStatusFilter(TaskStatusFilter filter) {
    if (_statusFilter == filter) return;
    _statusFilter = filter;
    notifyListeners();
  }

  void setPriorityFilter(String? priority) {
    if (_selectedPriority == priority) return;
    _selectedPriority = priority;
    notifyListeners();
  }

  void setCourseFilter(int? courseId) {
    if (_selectedCourseId == courseId) return;
    _selectedCourseId = courseId;
    notifyListeners();
  }

  void resetCourseFilterIfMatches(int deletedCourseId) {
    if (_selectedCourseId == deletedCourseId) {
      _selectedCourseId = null;
      notifyListeners();
    }
  }

  Future<void> setRemindersEnabled(bool enabled) async {
    _errorMessage = null;
    try {
      await _db.setRemindersEnabled(enabled);
      _remindersEnabled = enabled;
      notifyListeners();

      if (enabled) {
        await _notifications.requestPermissions();
        await _notifications.rescheduleAllPending(_tasks, enabled: true);
      } else {
        await _notifications.cancelAllReminders();
      }
    } catch (e) {
      _errorMessage = 'Gagal memperbarui pengaturan pengingat: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> addTask(TaskItem task) async {
    _errorMessage = null;
    try {
      final newId = await _db.insertTask(task);
      _tasks = await _db.getTasks();
      final inserted = _tasks.where((t) => t.id == newId).firstOrNull ??
          task.copyWith(id: newId);
      await _notifications.scheduleTaskReminders(
        inserted,
        enabled: _remindersEnabled,
      );
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal menambahkan tugas: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateTask(TaskItem task) async {
    _errorMessage = null;
    try {
      await _db.updateTask(task);
      _tasks = await _db.getTasks();
      final updated = task.id != null
          ? _tasks.where((t) => t.id == task.id).firstOrNull ?? task
          : task;
      await _notifications.scheduleTaskReminders(
        updated,
        enabled: _remindersEnabled,
      );
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal memperbarui tugas: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleTaskCompleted(TaskItem task) async {
    if (task.id == null) return;
    _errorMessage = null;
    final nextValue = !task.isCompleted;
    try {
      await _db.toggleTaskCompleted(task.id!, nextValue);
      _tasks = await _db.getTasks();
      final updated = _tasks.where((t) => t.id == task.id).firstOrNull;
      if (nextValue) {
        await _notifications.cancelTaskReminders(task.id!);
      } else if (updated != null) {
        await _notifications.scheduleTaskReminders(
          updated,
          enabled: _remindersEnabled,
        );
      }
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal memperbarui status tugas: $e';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteTask(int id) async {
    _errorMessage = null;
    try {
      await _notifications.cancelTaskReminders(id);
      await _db.deleteTask(id);
      _tasks = await _db.getTasks();
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal menghapus tugas: $e';
      notifyListeners();
      rethrow;
    }
  }
}
