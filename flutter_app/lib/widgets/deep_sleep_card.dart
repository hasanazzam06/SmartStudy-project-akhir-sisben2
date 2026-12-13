import 'package:material_ui/material_ui.dart';
import '../models/device_status.dart';

class DeepSleepCard extends StatelessWidget {
  final DeviceStatus deviceStatus;
  final bool isSleepPending;
  final Future<void> Function() onTriggerDeepSleep;

  const DeepSleepCard({
    super.key,
    required this.deviceStatus,
    required this.isSleepPending,
    required this.onTriggerDeepSleep,
  });

  Future<void> _confirmAndSleep(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.bedtime, color: Colors.indigo),
            SizedBox(width: 8),
            Text("Aktifkan Deep Sleep?"),
          ],
        ),
        content: const Text(
          "ESP32 akan mematikan Wi-Fi, layar OLED, dan lampu meja untuk menghemat daya.\n\n"
          "Perangkat TIDAK dapat dibangunkan melalui aplikasi ini dan hanya bisa diaktifkan kembali dengan menekan tombol fisik pada meja.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Batal"),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text("Tidurkan Sekarang"),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await onTriggerDeepSleep();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Perintah Deep Sleep dikirim ke ESP32..."),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isOnline = deviceStatus == DeviceStatus.online;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.bedtime_outlined, color: Colors.indigo),
                SizedBox(width: 8),
                Text(
                  "Mode Hemat Daya (Deep Sleep)",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              deviceStatus == DeviceStatus.deepSleep
                  ? "Perangkat sedang dalam mode Deep Sleep. Tekan tombol fisik pada meja untuk membangunkan."
                  : "Matikan seluruh sistem meja saat selesai belajar. Hanya dapat dibangunkan lewat tombol fisik ESP32.",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: (isOnline && !isSleepPending)
                    ? () => _confirmAndSleep(context)
                    : null,
                icon: isSleepPending
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.power_settings_new),
                label: Text(
                  deviceStatus == DeviceStatus.deepSleep
                      ? "Perangkat Sedang Tidur"
                      : (isSleepPending
                          ? "Mengirim Perintah Tidur..."
                          : "Sleep Now"),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}