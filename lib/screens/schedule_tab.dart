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

  static const List<String> _dayFilters = [
    'Semua',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
  ];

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

    final grouped = courseProvider.groupedFilteredCourses;

    return Column(
      children: [
        SizedBox(
          height: 58,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            itemCount: _dayFilters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final day = _dayFilters[index];
              final isSelected = courseProvider.selectedDay == day;
              return ChoiceChip(
                label: Text(day),
                selected: isSelected,
                onSelected: (_) => courseProvider.setSelectedDay(day),
              );
            },
          ),
        ),
        Expanded(
          child: grouped.isEmpty
              ? EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: courseProvider.selectedDay == 'Semua'
                      ? 'Belum ada jadwal kuliah'
                      : 'Tidak ada kuliah di hari ${courseProvider.selectedDay}',
                  subtitle:
                      'Tambahkan mata kuliah baru melalui tombol + di bawah.',
                  actionLabel: 'Tambah Matkul',
                  onAction: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CourseFormScreen(),
                      ),
                    );
                  },
                )
              : RefreshIndicator(
                  onRefresh: () => courseProvider.loadCourses(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: grouped.length,
                    itemBuilder: (context, index) {
                      final entry = grouped.entries.elementAt(index);
                      final isToday = entry.key == courseProvider.todayName;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  entry.key,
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
                                  '${entry.value.length} matkul',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ...entry.value.map(
                              (course) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: CourseCard(
                                  course: course,
                                  onEdit: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            CourseFormScreen(course: course),
                                      ),
                                    );
                                  },
                                  onDelete: () =>
                                      _confirmDelete(context, course),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
