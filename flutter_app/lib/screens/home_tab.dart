import 'package:material_ui/material_ui.dart';
import '../models/device_status.dart';
import '../models/moodle_task.dart';
import '../widgets/device_status_banner.dart';
import '../widgets/nearest_task_card.dart';
import '../widgets/moodle_task_tile.dart';

class HomeTab extends StatelessWidget {
  final DeviceStatus deviceStatus;
  final String wifiSsid;
  final List<MoodleTask> tasks;
  final int criticalMinutes;
  final bool isAlarmMuted;
  final VoidCallback onToggleMute;
  final void Function(MoodleTask task, bool isDone) onTaskDoneChanged;

  const HomeTab({
    super.key,
    required this.deviceStatus,
    required this.wifiSsid,
    required this.tasks,
    required this.criticalMinutes,
    required this.isAlarmMuted,
    required this.onToggleMute,
    required this.onTaskDoneChanged,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final activeTasks = tasks.where((t) => !t.isDone).toList()
      ..sort((a, b) => a.deadline.compareTo(b.deadline));

    final upcomingTasks =
        activeTasks.where((t) => t.deadline.isAfter(now)).toList();
    final nearestTask = upcomingTasks.isNotEmpty
        ? upcomingTasks.first
        : (activeTasks.isNotEmpty ? activeTasks.first : null);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DeviceStatusBanner(status: deviceStatus, wifiSsid: wifiSsid),
        const SizedBox(height: 16),
        if (nearestTask != null)
          NearestTaskCard(
            task: nearestTask,
            criticalMinutes: criticalMinutes,
            isAlarmMuted: isAlarmMuted,
            onToggleMute: onToggleMute,
          )
        else
          Card(
            color: Colors.green.shade50,
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 32),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      "Semua tugas Moodle selesai! Meja dalam mode santai.",
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Daftar Tugas Moodle (.ics)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              "${activeTasks.length} Aktif",
              style: TextStyle(color: Colors.grey.shade600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...tasks.map(
          (task) => MoodleTaskTile(
            task: task,
            onToggleDone: (val) => onTaskDoneChanged(task, val),
          ),
        ),
      ],
    );
  }
}