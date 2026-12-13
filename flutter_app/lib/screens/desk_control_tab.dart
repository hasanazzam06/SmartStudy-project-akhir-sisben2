import 'package:material_ui/material_ui.dart';
import '../models/device_status.dart';
import '../services/firebase_desk_service.dart';
import '../widgets/led_control_card.dart';
import '../widgets/pomodoro_timer_card.dart';
import '../widgets/deep_sleep_card.dart';

class DeskControlTab extends StatelessWidget {
  final DeviceStatus deviceStatus;
  final bool isAutoUrgencyMode;
  final Color selectedLedColor;
  final double ledBrightness;
  final bool isSleepPending;
  final FirebaseDeskService deskService;
  final ValueChanged<bool> onAutoModeChanged;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onBrightnessChanged;
  final Future<void> Function() onTriggerDeepSleep;

  const DeskControlTab({
    super.key,
    required this.deviceStatus,
    required this.isAutoUrgencyMode,
    required this.selectedLedColor,
    required this.ledBrightness,
    required this.isSleepPending,
    required this.deskService,
    required this.onAutoModeChanged,
    required this.onColorChanged,
    required this.onBrightnessChanged,
    required this.onTriggerDeepSleep,
  });

  @override
  Widget build(BuildContext context) {
    final isOnline = deviceStatus == DeviceStatus.online;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!isOnline)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              "⚠️ Kontrol dinonaktifkan sementara karena ESP32 tidak Online.",
              style: TextStyle(color: Colors.red.shade700, fontSize: 13),
            ),
          ),
        LedColorControlCard(
          isOnline: isOnline,
          isAutoUrgencyMode: isAutoUrgencyMode,
          selectedColor: selectedLedColor,
          brightness: ledBrightness,
          onAutoModeChanged: onAutoModeChanged,
          onColorChanged: onColorChanged,
          onBrightnessChanged: onBrightnessChanged,
        ),
        const SizedBox(height: 16),
        PomodoroTimerCard(
          isOnline: isOnline,
          deskService: deskService,
        ),
        const SizedBox(height: 16),
        DeepSleepCard(
          deviceStatus: deviceStatus,
          isSleepPending: isSleepPending,
          onTriggerDeepSleep: onTriggerDeepSleep,
        ),
      ],
    );
  }
}