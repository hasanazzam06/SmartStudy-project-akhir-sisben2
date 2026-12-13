import 'package:material_ui/material_ui.dart';
import '../models/device_status.dart';
import '../widgets/moodle_sync_card.dart';
import '../widgets/critical_threshold_card.dart';
import '../widgets/wifi_manager_card.dart';
import '../widgets/ota_firmware_card.dart';

class SettingsTab extends StatelessWidget {
  final TextEditingController icsUrlController;
  final String savedIcsUrl; // <-- Tambahkan ini
  final String moodleSyncStatus;
  final String moodleSyncError;
  final int criticalMinutes;
  final String wifiSsid;
  final int wifiRssi;
  final DeviceStatus deviceStatus;
  final String firmwareVersion;
  final VoidCallback onSyncMoodle;
  final Future<void> Function(int minutes) onUpdateCriticalMinutes;
  final Future<void> Function(String ssid, String password) onConnectWifi;
  final ValueChanged<String> onVersionUpdated;

  const SettingsTab({
    super.key,
    required this.icsUrlController,
    required this.savedIcsUrl, // <-- Tambahkan ini
    required this.moodleSyncStatus,
    required this.moodleSyncError,
    required this.criticalMinutes,
    required this.wifiSsid,
    required this.wifiRssi,
    required this.deviceStatus,
    required this.firmwareVersion,
    required this.onSyncMoodle,
    required this.onUpdateCriticalMinutes,
    required this.onConnectWifi,
    required this.onVersionUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final isOnline = deviceStatus == DeviceStatus.online;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        MoodleSyncCard(
          controller: icsUrlController,
          savedUrl: savedIcsUrl, // <-- Tambahkan ini
          syncStatus: moodleSyncStatus,
          syncError: moodleSyncError,
          onSyncPressed: onSyncMoodle,
        ),
        const SizedBox(height: 16),
        CriticalThresholdCard(
          criticalMinutes: criticalMinutes,
          onUpdateCriticalMinutes: onUpdateCriticalMinutes,
        ),
        const SizedBox(height: 16),
        WifiManagerCard(
          currentSsid: wifiSsid,
          currentRssi: wifiRssi,
          isConnected: isOnline,
          onConnectWifi: onConnectWifi,
        ),
        const SizedBox(height: 16),
        OtaFirmwareCard(
          isOnline: isOnline,
          currentVersion: firmwareVersion,
          onVersionUpdated: onVersionUpdated,
        ),
      ],
    );
  }
}