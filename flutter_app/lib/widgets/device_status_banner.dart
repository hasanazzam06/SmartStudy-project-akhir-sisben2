import 'package:material_ui/material_ui.dart';
import '../models/device_status.dart';

class DeviceStatusBanner extends StatelessWidget {
  final DeviceStatus status;
  final String wifiSsid;

  const DeviceStatusBanner({
    super.key,
    required this.status,
    required this.wifiSsid,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color textColor;
    final IconData icon;
    final String title;
    final String subtitle;

    switch (status) {
      case DeviceStatus.online:
        bgColor = Colors.green.shade50;
        textColor = Colors.green.shade800;
        icon = Icons.wifi;
        title = "ESP32 Online";
        subtitle = "Terhubung ke $wifiSsid • Sinkronisasi aktif";
        break;
      case DeviceStatus.deepSleep:
        bgColor = Colors.indigo.shade50;
        textColor = Colors.indigo.shade800;
        icon = Icons.bedtime;
        title = "Mode Hemat Daya (Deep Sleep)";
        subtitle =
            "Perangkat sedang tidur • Tekan tombol fisik pada meja untuk membangunkan";
        break;
      case DeviceStatus.offline:
        bgColor = Colors.red.shade50;
        textColor = Colors.red.shade800;
        icon = Icons.wifi_off;
        title = "Perangkat Mati / Terputus";
        subtitle = "Tidak ada respon heartbeat dari ESP32";
        break;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: textColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: textColor.withOpacity(0.15),
            child: Icon(icon, color: textColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: textColor,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: textColor.withOpacity(0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}