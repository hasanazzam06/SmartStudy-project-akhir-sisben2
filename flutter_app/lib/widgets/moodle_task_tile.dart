import 'package:material_ui/material_ui.dart';
import '../models/moodle_task.dart';

class MoodleTaskTile extends StatelessWidget {
  final MoodleTask task;
  final ValueChanged<bool> onToggleDone;

  const MoodleTaskTile({
    super.key,
    required this.task,
    required this.onToggleDone,
  });

  @override
  Widget build(BuildContext context) {
    final diff = task.deadline.difference(DateTime.now());
    final absDiff = diff.abs();
    final timeLabel = diff.isNegative
        ? "Terlewat ${absDiff.inHours} jam lalu"
        : "${absDiff.inHours} jam lagi";

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade300),
      ),
      child: CheckboxListTile(
        value: task.isDone,
        onChanged: (val) => onToggleDone(val ?? false),
        title: Text(
          task.title,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: task.isDone ? TextDecoration.lineThrough : null,
            color: task.isDone ? Colors.grey : Colors.black87,
          ),
        ),
        subtitle: Text(
          "${task.course} • $timeLabel",
          style: const TextStyle(fontSize: 12),
        ),
      ),
    );
  }
}