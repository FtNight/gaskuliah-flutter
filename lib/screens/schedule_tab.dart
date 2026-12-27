import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/course.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/course_card.dart';
import '../widgets/empty_state.dart';
import 'course_form_screen.dart';

class ScheduleTab extends StatelessWidget {
  const ScheduleTab({super.key});

  static const List<String> _days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

  int _initialTabIndex() {
    final todayName = Course.dayFromDateTime(DateTime.now());
    final index = _days.indexOf(todayName);
    return index == -1 ? 0 : index;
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
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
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
