import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/course.dart';

class ScheduleImportPayload {
  const ScheduleImportPayload({
    required this.courses,
    this.appName,
    this.semester,
    this.className,
    this.skippedInternalDuplicates = 0,
  });

  final List<Course> courses;
  final String? appName;
  final String? semester;
  final String? className;
  final int skippedInternalDuplicates;
}

class ScheduleJsonService {
  ScheduleJsonService._();

  static const String exportFileName = 'gaskuliah_jadwal_ganjil.json';
  static const String defaultSemester = 'Ganjil';
  static const String defaultClass = 'A';

  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');

  /// Normalisasi kunci unik untuk mencegah duplikasi mata kuliah saat import.
  static String duplicateKey(Course course) {
    final day = course.day.trim().toLowerCase();
    final start = course.startTime.trim();
    final end = course.endTime.trim();
    final name = course.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return '$day|$start|$end|$name';
  }

  static String encodeScheduleJson(
    List<Course> courses, {
    String semester = defaultSemester,
    String className = defaultClass,
    DateTime? exportedAt,
  }) {
    final timestamp = (exportedAt ?? DateTime.now()).toIso8601String();
    final payload = <String, dynamic>{
      'app': 'GasKuliah',
      'semester': semester,
      'class': className,
      'exported_at': timestamp,
      'courses': courses
          .map(
            (course) => <String, dynamic>{
              'day': course.day,
              'start_time': course.startTime,
              'end_time': course.endTime,
              'name': course.name,
              'room': course.room,
              'lecturer': course.lecturer,
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static String? _normalizeDay(String raw) {
    final lower = raw.trim().toLowerCase();
    for (final day in Course.dayOrder) {
      if (day.toLowerCase() == lower) {
        return day;
      }
    }
    return null;
  }

  static int _toMinutes(String hhmm) {
    final parts = hhmm.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  static String _requireNonEmptyString(
    Map<String, dynamic> map,
    String key,
    int itemNumber,
  ) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException(
        'Data #$itemNumber: field "$key" wajib ada dan tidak boleh kosong.',
      );
    }
    return value.trim();
  }

  static ScheduleImportPayload parseAndValidateScheduleJson(String rawJson) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const FormatException(
        'Format file JSON tidak valid atau rusak.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
        'Struktur JSON tidak valid: root harus berupa objek JSON.',
      );
    }

    final rawCourses = decoded['courses'];
    if (rawCourses is! List) {
      throw const FormatException(
        'Field "courses" wajib ada dan berupa array.',
      );
    }
    if (rawCourses.isEmpty) {
      throw const FormatException(
        'Daftar "courses" di file JSON kosong.',
      );
    }

    final parsedCourses = <Course>[];
    final seenKeys = <String>{};
    var skippedInternal = 0;

    for (var i = 0; i < rawCourses.length; i++) {
      final itemNumber = i + 1;
      final entry = rawCourses[i];
      if (entry is! Map<String, dynamic>) {
        throw FormatException(
          'Data #$itemNumber: setiap item courses harus berupa objek JSON.',
        );
      }

      final rawDay = _requireNonEmptyString(entry, 'day', itemNumber);
      final normalizedDay = _normalizeDay(rawDay);
      if (normalizedDay == null) {
        throw FormatException(
          'Data #$itemNumber: hari "$rawDay" tidak valid (gunakan Senin–Minggu).',
        );
      }

      final startTime = _requireNonEmptyString(entry, 'start_time', itemNumber);
      final endTime = _requireNonEmptyString(entry, 'end_time', itemNumber);

      if (!_timePattern.hasMatch(startTime)) {
        throw FormatException(
          'Data #$itemNumber: format start_time "$startTime" harus HH:mm (24 jam).',
        );
      }
      if (!_timePattern.hasMatch(endTime)) {
        throw FormatException(
          'Data #$itemNumber: format end_time "$endTime" harus HH:mm (24 jam).',
        );
      }
      if (_toMinutes(endTime) <= _toMinutes(startTime)) {
        throw FormatException(
          'Data #$itemNumber: end_time ($endTime) harus lebih besar dari start_time ($startTime).',
        );
      }

      final name = _requireNonEmptyString(entry, 'name', itemNumber);
      final roomRaw = entry['room'];
      final lecturerRaw = entry['lecturer'];
      final room =
          roomRaw is String && roomRaw.trim().isNotEmpty ? roomRaw.trim() : '-';
      final lecturer = lecturerRaw is String && lecturerRaw.trim().isNotEmpty
          ? lecturerRaw.trim()
          : '-';

      final course = Course(
        day: normalizedDay,
        startTime: startTime,
        endTime: endTime,
        name: name,
        room: room,
        lecturer: lecturer,
      );

      final key = duplicateKey(course);
      if (seenKeys.add(key)) {
        parsedCourses.add(course);
      } else {
        skippedInternal++;
      }
    }

    parsedCourses.sort(Course.compareBySchedule);

    return ScheduleImportPayload(
      courses: parsedCourses,
      appName: decoded['app'] is String ? decoded['app'] as String : null,
      semester:
          decoded['semester'] is String ? decoded['semester'] as String : null,
      className: decoded['class'] is String ? decoded['class'] as String : null,
      skippedInternalDuplicates: skippedInternal,
    );
  }

  static Future<File> exportAndShare(List<Course> courses) async {
    final jsonString = encodeScheduleJson(courses);
    final tempDir = await getTemporaryDirectory();
    final filePath = p.join(tempDir.path, exportFileName);
    final file = File(filePath);
    await file.writeAsString(jsonString, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'application/json',
            name: exportFileName,
          ),
        ],
        subject: 'Jadwal Kuliah GasKuliah (Semester Ganjil - Kelas A)',
        text: 'Backup jadwal kuliah GasKuliah ($exportFileName)',
      ),
    );
    return file;
  }

  static Future<ScheduleImportPayload?> pickAndParseJsonFile() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Pilih File Jadwal JSON',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final String content;
    try {
      content = utf8.decode(bytes);
    } on FormatException {
      throw const FormatException(
        'File tidak dapat dibaca sebagai teks UTF-8.',
      );
    }

    return parseAndValidateScheduleJson(content);
  }
}
