import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/course_provider.dart';
import '../providers/task_provider.dart';
import 'course_form_screen.dart';
import 'dashboard_tab.dart';
import 'schedule_tab.dart';
import 'settings_screen.dart';
import 'task_form_screen.dart';
import 'tasks_tab.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CourseProvider>().loadCourses();
      context.read<TaskProvider>().loadTasks();
    });
  }

  void _openAddSheet() {
    if (_currentIndex == 1) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const CourseFormScreen()),
      );
      return;
    }

    if (_currentIndex == 2) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const TaskFormScreen()),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.assignment_add),
                title: const Text('Tambah Tugas'),
                subtitle: const Text('Catat pengingat tugas dengan deadline'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TaskFormScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.calendar_month_rounded),
                title: const Text('Tambah Mata Kuliah'),
                subtitle: const Text('Masukkan jadwal kuliah baru'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CourseFormScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingTasks = context.watch<TaskProvider>().pendingCount;

    final pages = [
      DashboardTab(
        onGoToSchedule: () => setState(() => _currentIndex = 1),
        onGoToTasks: () => setState(() => _currentIndex = 2),
      ),
      const ScheduleTab(),
      const TasksTab(),
    ];

    final fabLabel = switch (_currentIndex) {
      1 => 'Tambah Matkul',
      2 => 'Tambah Tugas',
      _ => 'Tambah',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('GasKuliah'),
        actions: [
          Chip(
            visualDensity: VisualDensity.compact,
            side: BorderSide.none,
            backgroundColor: Colors.white.withValues(alpha: 0.16),
            avatar: const Icon(
              Icons.offline_pin_rounded,
              size: 16,
              color: Colors.white,
            ),
            label: const Text(
              'Offline',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSheet,
        icon: const Icon(Icons.add_rounded),
        label: Text(fabLabel),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Jadwal',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingTasks > 0,
              label: Text('$pendingTasks'),
              child: const Icon(Icons.task_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingTasks > 0,
              label: Text('$pendingTasks'),
              child: const Icon(Icons.task_rounded),
            ),
            label: 'Tugas',
          ),
        ],
      ),
    );
  }
}
