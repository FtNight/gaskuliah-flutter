import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_item.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/task_card.dart';
import 'task_form_screen.dart';

class TasksTab extends StatelessWidget {
  const TasksTab({super.key});

  Future<void> _confirmDelete(BuildContext context, TaskItem task) async {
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
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"${task.title}" telah dihapus.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final taskProvider = context.watch<TaskProvider>();
    final courses = context.watch<CourseProvider>().courses;

    if (taskProvider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (taskProvider.errorMessage != null && taskProvider.tasks.isEmpty) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        title: 'Gagal memuat tugas',
        subtitle: taskProvider.errorMessage!,
        actionLabel: 'Coba Lagi',
        onAction: () => taskProvider.loadTasks(),
      );
    }

    final filtered = taskProvider.filteredTasks;

    final validCourseFilter = taskProvider.selectedCourseId == null ||
        taskProvider.selectedCourseId == TaskProvider.unassignedCourseFilter ||
        courses.any((c) => c.id == taskProvider.selectedCourseId);
    final effectiveCourseFilter =
        validCourseFilter ? taskProvider.selectedCourseId : null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: SegmentedButton<TaskStatusFilter>(
                      segments: [
                        ButtonSegment(
                          value: TaskStatusFilter.all,
                          label: Text('Semua (${taskProvider.tasks.length})'),
                        ),
                        ButtonSegment(
                          value: TaskStatusFilter.pending,
                          label: Text('Belum (${taskProvider.pendingCount})'),
                        ),
                        ButtonSegment(
                          value: TaskStatusFilter.completed,
                          label:
                              Text('Selesai (${taskProvider.completedCount})'),
                        ),
                      ],
                      selected: {taskProvider.statusFilter},
                      onSelectionChanged: (selection) {
                        taskProvider.setStatusFilter(selection.first);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Semua Prioritas'),
                        selected: taskProvider.selectedPriority == null,
                        onSelected: (_) => taskProvider.setPriorityFilter(null),
                      ),
                    ),
                    ...TaskItem.priorities.map(
                      (priority) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(priority),
                          selected: taskProvider.selectedPriority == priority,
                          onSelected: (_) =>
                              taskProvider.setPriorityFilter(priority),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int?>(
                key: ValueKey(effectiveCourseFilter),
                initialValue: effectiveCourseFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Filter Mata Kuliah',
                  prefixIcon: Icon(Icons.filter_list_rounded),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Semua Mata Kuliah'),
                  ),
                  const DropdownMenuItem<int?>(
                    value: TaskProvider.unassignedCourseFilter,
                    child: Text('Tanpa Mata Kuliah (Umum)'),
                  ),
                  ...courses.map(
                    (course) => DropdownMenuItem<int?>(
                      value: course.id,
                      child: Text(
                        course.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (value) {
                  taskProvider.setCourseFilter(value);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? EmptyState(
                  icon: Icons.assignment_turned_in_outlined,
                  title: 'Tidak ada tugas ditemukan',
                  subtitle: taskProvider.tasks.isEmpty
                      ? 'Catat tugas kuliah pertamamu agar lebih teratur.'
                      : 'Coba ubah filter status atau mata kuliah.',
                  actionLabel: 'Tambah Tugas',
                  onAction: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TaskFormScreen(),
                      ),
                    );
                  },
                )
              : RefreshIndicator(
                  onRefresh: () => taskProvider.loadTasks(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final task = filtered[index];
                      return TaskCard(
                        task: task,
                        onToggle: () => taskProvider.toggleTaskCompleted(task),
                        onEdit: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TaskFormScreen(task: task),
                            ),
                          );
                        },
                        onDelete: () => _confirmDelete(context, task),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}
