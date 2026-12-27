import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/task_provider.dart';
import '../services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isUpdating = false;

  Future<void> _toggleReminders(bool value) async {
    setState(() => _isUpdating = true);
    final taskProvider = context.read<TaskProvider>();
    try {
      await taskProvider.setRemindersEnabled(value);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value
                ? 'Pengingat deadline diaktifkan (H-1 & 1 jam sebelum tenggat).'
                : 'Pengingat deadline dinonaktifkan. Semua jadwal notifikasi dibatalkan.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengubah pengaturan: $e')),
      );
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final taskProvider = context.watch<TaskProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Notifikasi & Pengingat',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: SwitchListTile(
              secondary: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  taskProvider.remindersEnabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: colorScheme.primary,
                ),
              ),
              title: const Text(
                'Pengingat Deadline Tugas',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Kirim notifikasi otomatis H-1 (24 jam) dan 1 jam sebelum tenggat tugas.',
              ),
              value: taskProvider.remindersEnabled,
              onChanged: _isUpdating ? null : _toggleReminders,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Informasi Aplikasi',
            style: textTheme.labelLarge?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.schedule_rounded),
                  title: Text('Zona Waktu Pengingat'),
                  subtitle: Text(
                    '${NotificationService.wibTimeZoneName} (WIB, UTC+7)',
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pending_actions_rounded),
                  title: const Text('Tugas Aktif Terjadwal'),
                  subtitle: Text(
                    taskProvider.remindersEnabled
                        ? '${taskProvider.pendingCount} tugas aktif akan diingatkan otomatis'
                        : 'Pengingat sedang nonaktif',
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.offline_pin_rounded),
                  title: Text('Penyimpanan Offline'),
                  subtitle: Text('SQLite lokal (gaskuliah.db)'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
