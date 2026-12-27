import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/course.dart';
import '../models/task_item.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/course_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/summary_stat_card.dart';
import '../widgets/task_card.dart';
import 'course_form_screen.dart';
import 'task_form_screen.dart';

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.onGoToSchedule,
    required this.onGoToTasks,
  });

  final VoidCallback onGoToSchedule;
  final VoidCallback onGoToTasks;

  String _greetingText() {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat pagi!';
    if (hour < 15) return 'Selamat siang!';
    if (hour < 18) return 'Selamat sore!';
    return 'Selamat malam!';
  }

  String _formatTodayHeader() {
    final now = DateTime.now();
    try {
      return DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(now);
    } catch (_) {
      return '${Course.dayFromDateTime(now)}, ${DateFormat('yyyy-MM-dd').format(now)}';
    }
  }

  Future<void> _confirmDeleteCourse(
    BuildContext context,
    Course course,
  ) async {
    if (course.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Mata Kuliah?'),
        content: Text(
          'Mata kuliah "${course.name}" akan dihapus. Tugas yang terkait tetap tersimpan sebagai tugas umum.',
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
  }

  Future<void> _confirmDeleteTask(BuildContext context, TaskItem task) async {
    if (task.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Tugas?'),
        content: Text('Tugas "${task.title}" akan dihapus permanen.'),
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
    await context.read<TaskProvider>().deleteTask(task.id!);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final courseProvider = context.watch<CourseProvider>();
    final taskProvider = context.watch<TaskProvider>();

    if (courseProvider.isLoading && taskProvider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final todayCourses = courseProvider.todayCourses;
    final nextSchedule = courseProvider.nextScheduledDay;
    final upcomingTasks = taskProvider.upcomingTasks;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          courseProvider.loadCourses(),
          taskProvider.loadTasks(),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  colorScheme.primary,
                  colorScheme.primary.withBlue(175),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_greetingText()} • GasKuliah',
                        style: textTheme.titleMedium?.copyWith(
                          color: colorScheme.onPrimary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Semester Ganjil • Kelas A • ${_formatTodayHeader()}',
                        style: textTheme.labelMedium?.copyWith(
                          color: colorScheme.onPrimary.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        todayCourses.isEmpty
                            ? nextSchedule != null
                                ? 'Hari ini libur kuliah. Jadwal terdekat: ${nextSchedule.day} (${nextSchedule.courses.length} matkul).'
                                : 'Belum ada jadwal kuliah. Tambahkan mata kuliah pertamamu!'
                            : 'Ada ${todayCourses.length} mata kuliah terjadwal hari ini.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onPrimary.withValues(alpha: 0.94),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.school_rounded,
                    size: 32,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: SummaryStatCard(
                  label: 'Total Matkul',
                  value: '${courseProvider.courses.length}',
                  icon: Icons.calendar_view_week_rounded,
                  accentColor: colorScheme.primary,
                  onTap: onGoToSchedule,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SummaryStatCard(
                  label: 'Tugas Aktif',
                  value: '${taskProvider.pendingCount}',
                  icon: Icons.pending_actions_rounded,
                  accentColor: colorScheme.secondary,
                  onTap: onGoToTasks,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SummaryStatCard(
                  label: 'Terlambat',
                  value: '${taskProvider.overdueCount}',
                  icon: Icons.warning_amber_rounded,
                  accentColor: const Color(0xFFB71C1C),
                  onTap: onGoToTasks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _SectionHeader(
            title: 'Jadwal Hari Ini (${courseProvider.todayName})',
            actionLabel: 'Lihat Semua',
            onAction: onGoToSchedule,
          ),
          const SizedBox(height: 10),
          if (todayCourses.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.secondary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    color: colorScheme.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nextSchedule != null
                              ? 'Hari ini bebas kelas • Jadwal terdekat: ${nextSchedule.day}'
                              : 'Hari ini bebas kelas',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSecondaryContainer,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          nextSchedule != null
                              ? 'Berikut mata kuliah berikutnya yang perlu dipersiapkan.'
                              : 'Belum ada jadwal kuliah tersimpan.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSecondaryContainer
                                .withValues(alpha: 0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (nextSchedule != null)
              ...nextSchedule.courses.map(
                (course) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: CourseCard(
                    course: course,
                    showDayBadge: true,
                    onEdit: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => CourseFormScreen(course: course),
                        ),
                      );
                    },
                    onDelete: () => _confirmDeleteCourse(context, course),
                  ),
                ),
              )
            else
              Card(
                margin: EdgeInsets.zero,
                child: EmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'Belum ada jadwal kuliah',
                  subtitle:
                      'Tambahkan jadwal mata kuliah dari tab Jadwal atau tombol +.',
                ),
              ),
          ] else
            ...todayCourses.map(
              (course) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: CourseCard(
                  course: course,
                  showDayBadge: true,
                  onEdit: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CourseFormScreen(course: course),
                      ),
                    );
                  },
                  onDelete: () => _confirmDeleteCourse(context, course),
                ),
              ),
            ),
          const SizedBox(height: 16),
          _SectionHeader(
            title: '3 Deadline Terdekat',
            actionLabel: 'Kelola Tugas',
            onAction: onGoToTasks,
          ),
          const SizedBox(height: 10),
          if (upcomingTasks.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: EmptyState(
                icon: Icons.task_alt_rounded,
                title: 'Belum ada tugas aktif',
                subtitle: 'Tambahkan pengingat tugas agar deadline tidak terlewat.',
                actionLabel: 'Tambah Tugas',
                onAction: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TaskFormScreen()),
                  );
                },
              ),
            )
          else
            ...upcomingTasks.map(
              (task) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TaskCard(
                  task: task,
                  onToggle: () => taskProvider.toggleTaskCompleted(task),
                  onEdit: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TaskFormScreen(task: task),
                      ),
                    );
                  },
                  onDelete: () => _confirmDeleteTask(context, task),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
        ),
        TextButton(
          onPressed: onAction,
          child: Text(actionLabel),
        ),
      ],
    );
  }
}
