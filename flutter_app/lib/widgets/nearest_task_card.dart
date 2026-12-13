import 'package:material_ui/material_ui.dart';
import '../models/moodle_task.dart';

class NearestTaskCard extends StatelessWidget {
  final MoodleTask task;
  final int criticalMinutes;
  final bool isAlarmMuted;
  final VoidCallback onToggleMute;

  const NearestTaskCard({
    super.key,
    required this.task,
    required this.criticalMinutes,
    required this.isAlarmMuted,
    required this.onToggleMute,
  });

  @override
  Widget build(BuildContext context) {
    final diff = task.deadline.difference(DateTime.now());
    final isOverdue = diff.isNegative;
    final absDiff = diff.abs();
    final isCritical = isOverdue || diff.inMinutes < criticalMinutes;

    final countdownText = absDiff.inDays > 0
        ? "${absDiff.inDays} Hari ${absDiff.inHours % 24} Jam"
        : "${absDiff.inHours} Jam ${absDiff.inMinutes % 60} Menit";

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isCritical
              ? [Colors.red.shade700, Colors.orange.shade700]
              : [const Color(0xFF1E3A8A), const Color(0xFF2563EB)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isCritical ? "⚠️ DEADLINE KRITIS" : "TUGAS TERDEKAT",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: onToggleMute,
                icon: Icon(
                  isAlarmMuted ? Icons.volume_off : Icons.volume_up,
                  size: 18,
                ),
                label: Text(isAlarmMuted ? "Muted" : "Mute Buzzer"),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            task.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            task.course,
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.timer_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 6),
              Text(
                isOverdue
                    ? "Terlewat: $countdownText lalu"
                    : "Sisa waktu: $countdownText",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}