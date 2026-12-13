import 'package:material_ui/material_ui.dart';

class CriticalThresholdCard extends StatelessWidget {
  final int criticalMinutes;
  final Future<void> Function(int minutes) onUpdateCriticalMinutes;

  const CriticalThresholdCard({
    super.key,
    required this.criticalMinutes,
    required this.onUpdateCriticalMinutes,
  });

  String _formatDuration(int minutes) {
    if (minutes < 60) return "$minutes Menit";
    final int hours = minutes ~/ 60;
    final int remMins = minutes % 60;
    if (remMins == 0) return "$hours Jam";
    return "$hours Jam $remMins Mnt";
  }

  Future<void> _showCustomDialog(BuildContext context) async {
    final controller = TextEditingController(text: criticalMinutes.toString());

    final int? customMins = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Atur Ambang Batas Kritis"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: "Waktu Sebelum Deadline (Menit)",
            hintText: "Contoh: 120 untuk 2 jam",
            suffixText: "menit",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Batal"),
          ),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(controller.text.trim());
              if (val != null && val >= 5 && val <= 10080) {
                Navigator.pop(ctx, val);
              }
            },
            child: const Text("Simpan"),
          ),
        ],
      ),
    );

    Future.delayed(const Duration(milliseconds: 300), () {
      controller.dispose();
    });

    if (customMins != null) {
      await _selectMinutes(context, customMins);
    }
  }

  Future<void> _selectMinutes(BuildContext context, int minutes) async {
    await onUpdateCriticalMinutes(minutes);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Batas kritis diubah ke ${_formatDuration(minutes)} ($minutes menit).",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.orange),
                    SizedBox(width: 8),
                    Text(
                      "Ambang Batas Deadline Kritis",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    _formatDuration(criticalMinutes),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "Menentukan kapan lampu meja & alarm masuk mode kritis sebelum deadline tugas.",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...[60, 180, 360, 720, 1440].map((mins) {
                  return ChoiceChip(
                    label: Text(_formatDuration(mins)),
                    selected: criticalMinutes == mins,
                    onSelected: (_) => _selectMinutes(context, mins),
                  );
                }),
                ActionChip(
                  avatar: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text("Custom..."),
                  onPressed: () => _showCustomDialog(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}