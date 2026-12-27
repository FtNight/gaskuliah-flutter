import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/task_item.dart';
import '../providers/course_provider.dart';
import '../providers/task_provider.dart';

class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task});

  final TaskItem? task;

  bool get isEditing => task != null;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late DateTime _dueDate;
  late TimeOfDay _dueTime;
  late String _priority;
  int? _selectedCourseId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.task;
    final defaultDate = DateTime.now().add(const Duration(days: 1));
    _titleController = TextEditingController(text: existing?.title ?? '');
    _descriptionController =
        TextEditingController(text: existing?.description ?? '');
    _dueDate = existing?.dueDate ??
        DateTime(defaultDate.year, defaultDate.month, defaultDate.day, 23, 59);
    _dueTime = existing != null
        ? TimeOfDay(hour: existing.dueDate.hour, minute: existing.dueDate.minute)
        : const TimeOfDay(hour: 23, minute: 59);
    _priority = existing?.priority ?? 'Sedang';
    _selectedCourseId = existing?.courseId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    try {
      return DateFormat('EEE, d MMM yyyy', 'id_ID').format(date);
    } catch (_) {
      return DateFormat('yyyy-MM-dd').format(date);
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (picked == null) return;
    setState(() {
      _dueDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _dueTime.hour,
        _dueTime.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime,
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    setState(() {
      _dueTime = picked;
      _dueDate = DateTime(
        _dueDate.year,
        _dueDate.month,
        _dueDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _saveTask() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final taskProvider = context.read<TaskProvider>();
    final combinedDueDate = DateTime(
      _dueDate.year,
      _dueDate.month,
      _dueDate.day,
      _dueTime.hour,
      _dueTime.minute,
    );

    final descriptionText = _descriptionController.text.trim();
    final task = TaskItem(
      id: widget.task?.id,
      title: _titleController.text.trim(),
      description: descriptionText.isEmpty ? null : descriptionText,
      dueDate: combinedDueDate,
      priority: _priority,
      isCompleted: widget.task?.isCompleted ?? false,
      courseId: _selectedCourseId,
    );

    try {
      if (widget.isEditing) {
        await taskProvider.updateTask(task);
      } else {
        await taskProvider.addTask(task);
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Terjadi kesalahan: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = context.watch<CourseProvider>().courses;
    final hasSelectedCourse =
        _selectedCourseId != null && courses.any((c) => c.id == _selectedCourseId);
    final effectiveCourseId = hasSelectedCourse ? _selectedCourseId : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isEditing ? 'Edit Tugas' : 'Tambah Tugas'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Judul Tugas',
                        hintText: 'Contoh: Laporan Modul 3 SQLite',
                        prefixIcon: Icon(Icons.assignment_outlined),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Judul tugas wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int?>(
                      initialValue: effectiveCourseId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Mata Kuliah (Opsional)',
                        prefixIcon: Icon(Icons.menu_book_rounded),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tanpa Mata Kuliah (Umum)'),
                        ),
                        ...courses.map(
                          (course) => DropdownMenuItem<int?>(
                            value: course.id,
                            child: Text(
                              '${course.name} (${course.day})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedCourseId = value);
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Tanggal Deadline',
                                prefixIcon: Icon(Icons.event_outlined),
                              ),
                              child: Text(
                                _formatDate(_dueDate),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: InkWell(
                            onTap: _pickTime,
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Jam',
                                prefixIcon: Icon(Icons.schedule_rounded),
                              ),
                              child: Text(
                                _formatTime(_dueTime),
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Prioritas',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'Rendah',
                          label: Text('Rendah'),
                        ),
                        ButtonSegment(
                          value: 'Sedang',
                          label: Text('Sedang'),
                        ),
                        ButtonSegment(
                          value: 'Tinggi',
                          label: Text('Tinggi'),
                        ),
                      ],
                      selected: {_priority},
                      onSelectionChanged: (selection) {
                        setState(() => _priority = selection.first);
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Catatan (Opsional)',
                        hintText: 'Detail instruksi, link materi, atau anggota kelompok',
                        alignLabelWithHint: true,
                        prefixIcon: Padding(
                          padding: EdgeInsets.only(bottom: 42),
                          child: Icon(Icons.notes_rounded),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _isSaving ? null : _saveTask,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              icon: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                widget.isEditing ? 'Simpan Perubahan' : 'Simpan Tugas',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
