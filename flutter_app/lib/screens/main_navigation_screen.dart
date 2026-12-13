import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import '../models/device_status.dart';
import '../models/moodle_task.dart';
import '../services/firebase_desk_service.dart';
import 'home_tab.dart';
import 'desk_control_tab.dart';
import 'settings_tab.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  final FirebaseDeskService _deskService = FirebaseDeskService();
  StreamSubscription<DatabaseEvent>? _deviceSub;

  int _selectedIndex = 0;
  String _firmwareVersion = "v1.0.0";

  // State Status Perangkat
  DeviceStatus _deviceStatus = DeviceStatus.online;
  String _wifiSsid = "Kos_WiFi_5G";
  int _wifiRssi = -58;

  // State Lampu WS2812B & Buzzer
  bool _isAutoUrgencyMode = true;
  Color _selectedLedColor = const Color(0xFFF59E0B);
  double _ledBrightness = 80.0;
  bool _isAlarmMuted = false;

  // State Konfigurasi & Deep Sleep
  int _criticalMinutes = 180;
  bool _isSleepPending = false;
  String _moodleSyncStatus = "idle";
  String _moodleSyncError = "";

  String _savedIcsUrl = "";
  bool _hasLoadedInitialUrl = false;

  final TextEditingController _icsUrlController = TextEditingController(
    text: "https://moodle.kampus.ac.id/calendar/export_execute.php?userid=1024",
  );

  final List<MoodleTask> _tasks = [
    MoodleTask(
      uid: "task-001",
      title: "Laporan Praktikum Embedded System",
      course: "Sistem Tertanam",
      deadline: DateTime.now().add(const Duration(hours: 2, minutes: 15)),
    ),
    MoodleTask(
      uid: "task-002",
      title: "Kuis Jaringan Komputer Lanjut",
      course: "Jaringan Komputer",
      deadline: DateTime.now().add(const Duration(days: 1, hours: 5)),
    ),
    MoodleTask(
      uid: "task-003",
      title: "Submit Proposal Tugas Akhir",
      course: "Metodologi Penelitian",
      deadline: DateTime.now().add(const Duration(days: 3, hours: 10)),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _listenToFirebase();
  }

  @override
  void dispose() {
    _deviceSub?.cancel();
    _icsUrlController.dispose();
    super.dispose();
  }

  void _listenToFirebase() {
    _deviceSub = _deskService.deviceStream.listen((DatabaseEvent event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null || !mounted) return;

      setState(() {
        // 1. Status ESP32 & Wi-Fi
        final statusMap = data['status'] as Map<dynamic, dynamic>? ?? {};
        final rawState = (statusMap['state'] ?? 'OFFLINE').toString();
        final lastSeen =
            FirebaseDeskService.parseInt(statusMap['last_seen_epoch'], 0);
        final nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;

        _firmwareVersion = (statusMap['fw_version'] ?? 'v1.0.0').toString();

        final wifiMap = statusMap['wifi'] as Map<dynamic, dynamic>? ?? {};
        _wifiSsid = (wifiMap['ssid'] ?? '-').toString();
        _wifiRssi = FirebaseDeskService.parseInt(wifiMap['rssi'], -100);

        if (rawState == 'DEEP_SLEEP') {
          _deviceStatus = DeviceStatus.deepSleep;
        } else if (rawState == 'ONLINE' && (nowEpoch - lastSeen).abs() < 30) {
          _deviceStatus = DeviceStatus.online;
        } else {
          _deviceStatus = DeviceStatus.offline;
        }

        // 2. Kontrol & Konfigurasi
        final controlMap = data['control'] as Map<dynamic, dynamic>? ?? {};
        _isAlarmMuted = (controlMap['mute_buzzer'] ?? false) as bool;
        _isSleepPending = (controlMap['sleep_now'] ?? false) as bool;

        // final configMap = data['config'] as Map<dynamic, dynamic>? ?? {};
        // final remoteUrl = (configMap['ics_url'] ?? '').toString();
        // if (remoteUrl.isNotEmpty && _icsUrlController.text != remoteUrl) {
        //   _icsUrlController.text = remoteUrl;
        // }
        final configMap = data['config'] as Map<dynamic, dynamic>? ?? {};
        final remoteUrl = (configMap['ics_url'] ?? '').toString();
        _savedIcsUrl = remoteUrl;

        // Isi controller HANYA SEKALI saat pertama kali dapat data dari Firebase
        if (!_hasLoadedInitialUrl && remoteUrl.isNotEmpty) {
          _icsUrlController.text = remoteUrl;
          _hasLoadedInitialUrl = true;
        }
        _criticalMinutes =
            FirebaseDeskService.parseInt(configMap['critical_minutes'], 180);

        final prevSyncStatus = _moodleSyncStatus;
        final newSyncStatus = (configMap['sync_status'] ?? 'idle').toString();
        final newSyncError = (configMap['sync_error'] ?? '').toString();

        _moodleSyncStatus = newSyncStatus;
        _moodleSyncError = newSyncError;

        if (prevSyncStatus == 'syncing' && newSyncStatus == 'ok') {
          _showSnackBar(
            "Jadwal Moodle (.ics) berhasil diperbarui!",
            color: Colors.green.shade700,
          );
        } else if (prevSyncStatus == 'syncing' && newSyncStatus == 'failed') {
          _showSnackBar(
            "Sinkronisasi Moodle gagal: ${newSyncError.isNotEmpty ? newSyncError : 'Periksa URL .ics'}",
            color: Colors.red.shade700,
          );
        }

        // 3. Lampu WS2812B
        final ledMap = data['led'] as Map<dynamic, dynamic>? ?? {};
        _isAutoUrgencyMode = (ledMap['auto_mode'] ?? true) as bool;
        final int r = FirebaseDeskService.parseInt(ledMap['r'], 245);
        final int g = FirebaseDeskService.parseInt(ledMap['g'], 158);
        final int b = FirebaseDeskService.parseInt(ledMap['b'], 11);
        final int rawBright =
            FirebaseDeskService.parseInt(ledMap['brightness'], 204);

        _selectedLedColor = Color.fromARGB(255, r, g, b);
        _ledBrightness = ((rawBright / 255.0) * 100.0).clamp(5.0, 100.0);

        // 4. Daftar Tugas Moodle
        final tasksMap = data['tasks'] as Map<dynamic, dynamic>? ?? {};
        final List<MoodleTask> parsedTasks = [];

        tasksMap.forEach((uid, val) {
          if (val is Map) {
            parsedTasks.add(MoodleTask.fromMap(uid.toString(), val));
          }
        });

        _tasks
          ..clear()
          ..addAll(parsedTasks);
      });
    });
  }

  void _showSnackBar(String message, {Color? color}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), backgroundColor: color),
      );
    });
  }

  // void _cycleDeviceStatus() {
  //   setState(() {
  //     if (_deviceStatus == DeviceStatus.online) {
  //       _deviceStatus = DeviceStatus.deepSleep;
  //     } else if (_deviceStatus == DeviceStatus.deepSleep) {
  //       _deviceStatus = DeviceStatus.offline;
  //     } else {
  //       _deviceStatus = DeviceStatus.online;
  //     }
  //   });
  // }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeTab(
        deviceStatus: _deviceStatus,
        wifiSsid: _wifiSsid,
        tasks: _tasks,
        criticalMinutes: _criticalMinutes,
        isAlarmMuted: _isAlarmMuted,
        onToggleMute: () {
          final nextMute = !_isAlarmMuted;
          setState(() => _isAlarmMuted = nextMute);
          _deskService.setMuteBuzzer(nextMute);
        },
        onTaskDoneChanged: (task, isDone) {
          setState(() => task.isDone = isDone);
          _deskService.setTaskDone(task.uid, isDone);
        },
      ),
      DeskControlTab(
        deviceStatus: _deviceStatus,
        isAutoUrgencyMode: _isAutoUrgencyMode,
        selectedLedColor: _selectedLedColor,
        ledBrightness: _ledBrightness,
        isSleepPending: _isSleepPending,
        deskService: _deskService,
        onAutoModeChanged: (val) {
          setState(() => _isAutoUrgencyMode = val);
          _deskService.setLedAutoMode(val);
        },
        onColorChanged: (newColor) {
          setState(() => _selectedLedColor = newColor);
          _deskService.setLedColor(newColor);
        },
        onBrightnessChanged: (newBrightness) {
          setState(() => _ledBrightness = newBrightness);
          _deskService.setLedBrightness(newBrightness);
        },
        onTriggerDeepSleep: () async {
          setState(() => _isSleepPending = true);
          await _deskService.triggerDeepSleep();
        },
      ),
      SettingsTab(
        icsUrlController: _icsUrlController,
        savedIcsUrl: _savedIcsUrl, // <-- Tambahkan ini
        moodleSyncStatus: _moodleSyncStatus,
        moodleSyncError: _moodleSyncError,
        criticalMinutes: _criticalMinutes,
        wifiSsid: _wifiSsid,
        wifiRssi: _wifiRssi,
        deviceStatus: _deviceStatus,
        firmwareVersion: _firmwareVersion,
        onSyncMoodle: () {
          setState(() {
            _moodleSyncStatus = 'syncing';
            _moodleSyncError = '';
          });
          _deskService.syncMoodleUrl(_icsUrlController.text);
        },
        onUpdateCriticalMinutes: (minutes) async {
          setState(() => _criticalMinutes = minutes);
          await _deskService.updateCriticalMinutes(minutes);
        },
        onConnectWifi: (newSsid, password) async {
          await _deskService.connectWifi(newSsid, password);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  "Kredensial '$newSsid' dikirim ke ESP32. Menunggu perpindahan jaringan...",
                ),
              ),
            );
          }
        },
        onVersionUpdated: (newVersion) {
          setState(() => _firmwareVersion = newVersion);
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Smart Study Desk",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        // actions: [
        //   IconButton(
        //     tooltip: "Simulasi Status ESP32",
        //     icon: const Icon(Icons.sync_problem_outlined),
        //     onPressed: _cycleDeviceStatus,
        //   ),
        // ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: "Tugas",
          ),
          NavigationDestination(
            icon: Icon(Icons.lightbulb_outline),
            selectedIcon: Icon(Icons.lightbulb),
            label: "Kontrol Meja",
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: "Perangkat",
          ),
        ],
      ),
    );
  }
}