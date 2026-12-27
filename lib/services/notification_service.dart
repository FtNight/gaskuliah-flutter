import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/task_item.dart';

class ReminderTimes {
  const ReminderTimes({
    required this.deadlineWib,
    this.hMinusOne,
    this.oneHourBefore,
  });

  final tz.TZDateTime deadlineWib;
  final tz.TZDateTime? hMinusOne;
  final tz.TZDateTime? oneHourBefore;
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String wibTimeZoneName = 'Asia/Jakarta';
  static const String channelId = 'gaskuliah_task_reminders';
  static const String channelName = 'Pengingat Tugas';
  static const String channelDescription =
      'Notifikasi pengingat deadline tugas H-1 dan 1 jam sebelum tenggat (WIB).';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _timeZoneInitialized = false;
  bool _pluginInitialized = false;

  static int hMinusOneId(int taskId) => taskId * 2;
  static int oneHourBeforeId(int taskId) => taskId * 2 + 1;

  void ensureTimeZoneInitialized() {
    if (_timeZoneInitialized) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation(wibTimeZoneName));
    _timeZoneInitialized = true;
  }

  tz.Location get wibLocation {
    ensureTimeZoneInitialized();
    return tz.getLocation(wibTimeZoneName);
  }

  /// Menghitung jadwal pengingat H-1 dan 1 jam sebelum tenggat dalam zona WIB (`Asia/Jakarta`).
  /// Waktu yang sudah lewat dibandingkan [now] otomatis bernilai `null`.
  ReminderTimes computeReminderTimes(DateTime dueDate, {DateTime? now}) {
    final location = wibLocation;
    final nowTz = now != null
        ? tz.TZDateTime.from(now, location)
        : tz.TZDateTime.now(location);

    final deadlineTz = tz.TZDateTime(
      location,
      dueDate.year,
      dueDate.month,
      dueDate.day,
      dueDate.hour,
      dueDate.minute,
    );

    final candidateHMinusOne = deadlineTz.subtract(const Duration(days: 1));
    final candidateOneHour = deadlineTz.subtract(const Duration(hours: 1));

    return ReminderTimes(
      deadlineWib: deadlineTz,
      hMinusOne: candidateHMinusOne.isAfter(nowTz) ? candidateHMinusOne : null,
      oneHourBefore: candidateOneHour.isAfter(nowTz) ? candidateOneHour : null,
    );
  }

  Future<void> initialize() async {
    ensureTimeZoneInitialized();
    if (_pluginInitialized) return;

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const linuxSettings = LinuxInitializationSettings(
      defaultActionName: 'Buka GasKuliah',
    );
    const windowsSettings = WindowsInitializationSettings(
      appName: 'GasKuliah',
      appUserModelId: 'com.gaskuliah.gaskuliah',
      guid: '8f1c7e44-2c6a-4f33-b12e-4f08d6c7a129',
    );

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
      macOS: darwinSettings,
      linux: linuxSettings,
      windows: windowsSettings,
    );

    try {
      await _plugin.initialize(settings: settings);
      _pluginInitialized = true;
    } catch (e) {
      debugPrint('Inisialisasi notifikasi lokal gagal: $e');
    }
  }

  Future<bool> requestPermissions() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final granted = await androidPlugin?.requestNotificationsPermission();
        return granted ?? true;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        final granted = await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macPlugin = _plugin.resolvePlatformSpecificImplementation<
            MacOSFlutterLocalNotificationsPlugin>();
        final granted = await macPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted ?? false;
      }
      return true;
    } catch (e) {
      debugPrint('Gagal meminta izin notifikasi: $e');
      return false;
    }
  }

  NotificationDetails _buildNotificationDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  Future<AndroidScheduleMode> _resolveAndroidScheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await androidPlugin?.canScheduleExactNotifications();
      if (canExact == true) {
        return AndroidScheduleMode.exactAllowWhileIdle;
      }
    } catch (_) {
      // Fallback aman ke mode inexact jika izin exact alarm tidak tersedia.
    }
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  String _formatHourMinute(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm WIB';
  }

  Future<void> scheduleTaskReminders(
    TaskItem task, {
    required bool enabled,
  }) async {
    final taskId = task.id;
    if (taskId == null) return;

    await cancelTaskReminders(taskId);

    if (!enabled || task.isCompleted) return;
    if (!_pluginInitialized) {
      await initialize();
      if (!_pluginInitialized) return;
    }

    final reminders = computeReminderTimes(task.dueDate);
    if (reminders.hMinusOne == null && reminders.oneHourBefore == null) return;

    final scheduleMode = await _resolveAndroidScheduleMode();
    final details = _buildNotificationDetails();
    final courseSuffix =
        task.courseName != null && task.courseName!.trim().isNotEmpty
            ? ' (${task.courseName})'
            : '';
    final deadlineClock = _formatHourMinute(reminders.deadlineWib);

    try {
      if (reminders.hMinusOne != null) {
        await _plugin.zonedSchedule(
          id: hMinusOneId(taskId),
          title: 'Pengingat Besok (H-1) • GasKuliah',
          body:
              'Tugas "${task.title}"$courseSuffix jatuh tempo besok pukul $deadlineClock.',
          scheduledDate: reminders.hMinusOne!,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          payload: 'task:$taskId:h-1',
        );
      }

      if (reminders.oneHourBefore != null) {
        await _plugin.zonedSchedule(
          id: oneHourBeforeId(taskId),
          title: 'Deadline 1 Jam Lagi • GasKuliah',
          body:
              'Tugas "${task.title}"$courseSuffix jatuh tempo pukul $deadlineClock.',
          scheduledDate: reminders.oneHourBefore!,
          notificationDetails: details,
          androidScheduleMode: scheduleMode,
          payload: 'task:$taskId:1h',
        );
      }
    } catch (e) {
      debugPrint('Gagal menjadwalkan pengingat tugas #$taskId: $e');
    }
  }

  Future<void> cancelTaskReminders(int taskId) async {
    if (!_pluginInitialized) return;
    try {
      await _plugin.cancel(id: hMinusOneId(taskId));
      await _plugin.cancel(id: oneHourBeforeId(taskId));
    } catch (e) {
      debugPrint('Gagal membatalkan pengingat tugas #$taskId: $e');
    }
  }

  Future<void> cancelAllReminders() async {
    if (!_pluginInitialized) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Gagal membatalkan semua pengingat: $e');
    }
  }

  Future<void> rescheduleAllPending(
    List<TaskItem> tasks, {
    required bool enabled,
  }) async {
    await cancelAllReminders();
    if (!enabled) return;

    for (final task in tasks) {
      if (!task.isCompleted && task.id != null) {
        await scheduleTaskReminders(task, enabled: true);
      }
    }
  }
}
