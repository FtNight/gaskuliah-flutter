import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/course.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../services/schedule_json_service.dart';
import '../widgets/course_card.dart';
import '../widgets/empty_state.dart';
import 'course_form_screen.dart';

enum _ImportMode { append, replace }

class ScheduleTab extends StatefulWidget {
  const ScheduleTab({super.key});

  @override
  State<ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<ScheduleTab> {
  static const List<String> _days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  bool _isProcessingJson = false;

  int _initialTabIndex() {
    final todayName = Course.dayFromDateTime(DateTime.now());
    final index = _days.indexOf(todayName);
    return index == -1 ? 0 : index;
  }

  Future<void> _showInfoDialog({
    required String title,
    required String message,
  }) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleExportJson() async {
    final courseProvider = context.read<CourseProvider>();
    if (courseProvider.courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak ada jadwal kuliah untuk di-export.'),
        ),
      );
      return;
    }

    setState(() => _isProcessingJson = true);
    try {
      await ScheduleJsonService.exportAndShare(courseProvider.courses);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'File ${ScheduleJsonService.exportFileName} siap dibagikan.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await _showInfoDialog(
        title: 'Export Gagal',
        message: 'Tidak dapat mengekspor jadwal ke JSON.\n\nDetail: $e',
      );
    } finally {
      if (mounted) setState(() => _isProcessingJson = false);
    }
  }

  Future<void> _handleImportJson() async {
    setState(() => _isProcessingJson = true);
    ScheduleImportPayload? payload;
    try {
      payload = await ScheduleJsonService.pickAndParseJsonFile();
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingJson = false);
      await _showInfoDialog(
        title: 'File JSON Tidak Valid',
        message: e.message,
      );
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() => _isProcessingJson = false);
      await _showInfoDialog(
        title: 'Import Gagal',
        message: 'Tidak dapat membaca file jadwal.\n\nDetail: $e',
      );
      return;
    } finally {
      if (mounted) setState(() => _isProcessingJson = false);
    }

    if (payload == null || !mounted) return;

    final metaParts = <String>[
      if (payload.appName != null) payload.appName!,
      if (payload.semester != null) 'Semester ${payload.semester}',
      if (payload.className != null) 'Kelas ${payload.className}',
    ];
    final duplicateNote = payload.skippedInternalDuplicates > 0
        ? '\n• ${payload.skippedInternalDuplicates} entri duplikat di dalam file diabaikan otomatis.'
        : '';

    final mode = await showDialog<_ImportMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pilih Mode Import Jadwal'),
        content: Text(
          'Ditemukan ${payload!.courses.length} mata kuliah valid'
          '${metaParts.isNotEmpty ? ' (${metaParts.join(' • ')})' : ''}.'
          '$duplicateNote\n\n'
          '• Gabung (Append): tambahkan hanya mata kuliah yang belum ada.\n'
          '• Timpa (Replace): hapus semua jadwal lama lalu ganti dengan isi file. Tugas terkait akan berubah menjadi tugas umum.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(_ImportMode.append),
            child: const Text('Gabung'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(_ImportMode.replace),
            child: const Text('Timpa'),
          ),
        ],
      ),
    );

    if (mode == null || !mounted) return;

    setState(() => _isProcessingJson = true);
    final courseProvider = context.read<CourseProvider>();
    final taskProvider = context.read<TaskProvider>();

    try {
      if (mode == _ImportMode.append) {
        final result = await courseProvider.appendCourses(payload.courses);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import selesai (Gabung): ${result.added} ditambahkan, ${result.skipped} duplikat dilewati.',
            ),
          ),
        );
      } else {
        final count = await courseProvider.replaceCourses(payload.courses);
        await taskProvider.loadTasks();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import selesai (Timpa): jadwal diganti dengan $count mata kuliah.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      await _showInfoDialog(
        title: 'Import Gagal',
        message: 'Terjadi kesalahan saat menyimpan jadwal.\n\nDetail: $e',
      );
    } finally {
      if (mounted) setState(() => _isProcessingJson = false);
    }
  }

  Future<void> _confirmDelete(BuildContext context, Course course) async {
    if (course.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Mata Kuliah?'),
        content: Text(
          'Mata kuliah "${course.name}" akan dihapus. Tugas yang terhubung tidak akan ikut terhapus dan berubah menjadi tugas umum.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    await context.read<CourseProvider>().deleteCourse(course.id!);
    if (!context.mounted) return;
    final taskProvider = context.read<TaskProvider>();
    taskProvider.resetCourseFilterIfMatches(course.id!);
    await taskProvider.loadTasks();

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${course.name}" telah dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final courseProvider = context.watch<CourseProvider>();

    if (courseProvider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (courseProvider.errorMessage != null && courseProvider.courses.isEmpty) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat jadwal',
        subtitle: courseProvider.errorMessage!,
        actionLabel: 'Coba Lagi',
        onAction: () => courseProvider.loadCourses(),
      );
    }

    return DefaultTabController(
      length: _days.length,
      initialIndex: _initialTabIndex(),
      child: Column(
        children: [
          Material(
            color: Colors.white,
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: colorScheme.primary,
              unselectedLabelColor: colorScheme.onSurfaceVariant,
              indicatorColor: colorScheme.primary,
              indicatorWeight: 3,
              labelStyle: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              tabs: _days.map((day) {
                final count = courseProvider.coursesForDay(day).length;
                final isToday = day == courseProvider.todayName;
                return Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(day),
                      if (count > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: isToday
                                ? colorScheme.primary
                                : colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$count',
                            style: textTheme.labelSmall?.copyWith(
                              color: isToday
                                  ? colorScheme.onPrimary
                                  : colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            color: colorScheme.surface,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isProcessingJson ? null : _handleExportJson,
                    icon: const Icon(Icons.upload_file_rounded, size: 18),
                    label: const Text('Export JSON'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isProcessingJson ? null : _handleImportJson,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Import JSON'),
                  ),
                ),
                if (_isProcessingJson) ...[
                  const SizedBox(width: 10),
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: _days.map((day) {
                final dayCourses = courseProvider.coursesForDay(day);
                final isToday = day == courseProvider.todayName;

                if (dayCourses.isEmpty) {
                  return EmptyState(
                    icon: Icons.event_busy_outlined,
                    title: 'Tidak ada kuliah di hari $day',
                    subtitle:
                        'Tambahkan jadwal baru jika ada kelas atau kelas pengganti di hari $day.',
                    actionLabel: 'Tambah Matkul',
                    onAction: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CourseFormScreen(),
                        ),
                      );
                    },
                  );
                }

                return RefreshIndicator(
                  onRefresh: () => courseProvider.loadCourses(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 96),
                    children: [
                      Row(
                        children: [
                          Text(
                            'Jadwal $day',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          if (isToday) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                'Hari Ini',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colorScheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            '${dayCourses.length} matkul',
                            style: textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...dayCourses.map(
                        (course) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CourseCard(
                            course: course,
                            showDayBadge: true,
                            onEdit: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      CourseFormScreen(course: course),
                                ),
                              );
                            },
                            onDelete: () => _confirmDelete(context, course),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
