import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';

class FirebaseDeskService {
  final DatabaseReference _deviceRef =
      FirebaseDatabase.instance.ref('device_01');

  Stream<DatabaseEvent> get deviceStream => _deviceRef.onValue;
  Stream<DatabaseEvent> get pomodoroStream =>
      _deviceRef.child('pomodoro').onValue;

  // --- HELPER PARSING ---
  static int parseInt(dynamic val, int fallback) {
    if (val is int) return val;
    if (val is double) return val.round();
    return int.tryParse(val?.toString() ?? '') ?? fallback;
  }

  // --- KONTROL UMUM & DEEP SLEEP ---
  Future<void> setMuteBuzzer(bool mute) {
    return _deviceRef.child('control').update({'mute_buzzer': mute});
  }

  Future<void> triggerDeepSleep() {
    return _deviceRef.child('control').update({'sleep_now': true});
  }

  // --- TUGAS MOODLE ---
  Future<void> setTaskDone(String uid, bool isDone) {
    return _deviceRef.child('tasks/$uid').update({'is_done': isDone});
  }

  Future<void> syncMoodleUrl(String url) {
    return _deviceRef.child('config').update({
      'ics_url': url.trim(),
      'sync_status': 'syncing',
      'sync_error': '',
      'sync_now': true,
    });
  }

  Future<void> updateCriticalMinutes(int minutes) {
    return _deviceRef.child('config').update({
      'critical_minutes': minutes,
    });
  }

  // --- LAMPU WS2812B ---
  Future<void> setLedAutoMode(bool autoMode) {
    return _deviceRef.child('led').update({'auto_mode': autoMode});
  }

  Future<void> setLedColor(Color color) {
    return _deviceRef.child('led').update({
      'auto_mode': false,
      'r': color.red,
      'g': color.green,
      'b': color.blue,
    });
  }

  Future<void> setLedBrightness(double percentage) {
    final int espBright = ((percentage / 100.0) * 255).round().clamp(0, 255);
    return _deviceRef.child('led').update({'brightness': espBright});
  }

  // --- POMODORO ---
  Future<void> updatePomodoroState({
    required String state,
    int? durationSec,
    required int remainingSec,
    required int endEpoch,
    bool? soundAlert,
  }) {
    final Map<String, dynamic> payload = {
      'state': state,
      'remaining_sec': remainingSec,
      'end_epoch': endEpoch,
    };
    if (durationSec != null) payload['duration_sec'] = durationSec;
    if (soundAlert != null) payload['sound_alert'] = soundAlert;

    return _deviceRef.child('pomodoro').update(payload);
  }

  // --- WI-FI ---
  Future<void> connectWifi(String ssid, String password) {
    return _deviceRef.child('wifi_mgr').update({
      'new_ssid': ssid,
      'new_pass': password,
      'connect_trigger': true,
    });
  }
}