import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import '../services/firebase_desk_service.dart';

class PomodoroTimerCard extends StatefulWidget {
  final bool isOnline;
  final FirebaseDeskService deskService;

  const PomodoroTimerCard({
    super.key,
    required this.isOnline,
    required this.deskService,
  });

  @override
  State<PomodoroTimerCard> createState() => _PomodoroTimerCardState();
}

class _PomodoroTimerCardState extends State<PomodoroTimerCard> {
  int _pomodoroSeconds = 25 * 60;
  int _pomodoroDuration = 25 * 60;
  int _focusDurationSec = 25 * 60;
  int _breakDurationSec = 5 * 60;
  int _endEpoch = 0;

  bool _isTimerRunning = false;
  bool _isBreakMode = false;

  Timer? _timer;
  StreamSubscription<DatabaseEvent>? _pomodoroSub;

  @override
  void initState() {
    super.initState();
    _listenPomodoroState();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pomodoroSub?.cancel();
    super.dispose();
  }

  void _listenPomodoroState() {
    _pomodoroSub = widget.deskService.pomodoroStream.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null || !mounted) return;

      final String state = (data['state'] ?? 'idle').toString();
      final int durationSec =
          FirebaseDeskService.parseInt(data['duration_sec'], 1500);
      final int remainingSec =
          FirebaseDeskService.parseInt(data['remaining_sec'], durationSec);
      final int endEpoch = FirebaseDeskService.parseInt(data['end_epoch'], 0);
      final bool shouldRun = (state == 'focus' || state == 'break');

      int actualRemaining = remainingSec;
      if (shouldRun && endEpoch > 0) {
        final int nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        actualRemaining = (endEpoch - nowEpoch).clamp(0, durationSec);
      }

      setState(() {
        if (state == 'break') {
          _isBreakMode = true;
        } else if (state == 'focus') {
          _isBreakMode = false;
        }

        _pomodoroDuration = durationSec;
        _endEpoch = endEpoch;
        _pomodoroSeconds = actualRemaining;

        if (_isBreakMode) {
          _breakDurationSec = durationSec;
        } else {
          _focusDurationSec = durationSec;
        }
      });

      if (shouldRun && actualRemaining > 0) {
        if (!_isTimerRunning) {
          _startLocalTimer();
        }
      } else {
        _timer?.cancel();
        if (_isTimerRunning) {
          setState(() => _isTimerRunning = false);
        }
      }
    });
  }

  void _startLocalTimer() {
    _timer?.cancel();
    setState(() => _isTimerRunning = true);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final int nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final int left =
          (_endEpoch > 0) ? (_endEpoch - nowEpoch) : (_pomodoroSeconds - 1);

      if (left > 0) {
        setState(() => _pomodoroSeconds = left);
      } else {
        timer.cancel();
        setState(() {
          _isTimerRunning = false;
          _pomodoroSeconds = 0;
        });
        widget.deskService.updatePomodoroState(
          state: 'idle',
          remainingSec: 0,
          endEpoch: 0,
          soundAlert: true,
        );
      }
    });
  }

  Future<void> _togglePomodoro() async {
    if (!widget.isOnline) return;

    if (_isTimerRunning) {
      _timer?.cancel();
      setState(() {
        _isTimerRunning = false;
        _endEpoch = 0;
      });
      await widget.deskService.updatePomodoroState(
        state: 'paused',
        remainingSec: _pomodoroSeconds,
        endEpoch: 0,
      );
    } else {
      if (_pomodoroSeconds <= 0) {
        _pomodoroSeconds = _pomodoroDuration;
      }
      final int nowEpoch = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final int targetEndEpoch = nowEpoch + _pomodoroSeconds;

      setState(() => _endEpoch = targetEndEpoch);
      _startLocalTimer();

      await widget.deskService.updatePomodoroState(
        state: _isBreakMode ? 'break' : 'focus',
        durationSec: _pomodoroDuration,
        remainingSec: _pomodoroSeconds,
        endEpoch: targetEndEpoch,
        soundAlert: false,
      );
    }
  }

  Future<void> _resetPomodoro() async {
    _timer?.cancel();
    setState(() {
      _isTimerRunning = false;
      _endEpoch = 0;
      _pomodoroSeconds = _pomodoroDuration;
    });
    await widget.deskService.updatePomodoroState(
      state: 'idle',
      durationSec: _pomodoroDuration,
      remainingSec: _pomodoroDuration,
      endEpoch: 0,
      soundAlert: false,
    );
  }

  Future<void> _switchPomodoroMode(bool breakMode) async {
    _timer?.cancel();
    final int newDuration = breakMode ? _breakDurationSec : _focusDurationSec;
    setState(() {
      _isBreakMode = breakMode;
      _isTimerRunning = false;
      _endEpoch = 0;
      _pomodoroDuration = newDuration;
      _pomodoroSeconds = newDuration;
    });
    await widget.deskService.updatePomodoroState(
      state: 'idle',
      durationSec: newDuration,
      remainingSec: newDuration,
      endEpoch: 0,
      soundAlert: false,
    );
  }

  Future<void> _showCustomDurationDialog() async {
    final controller = TextEditingController(
      text: (_pomodoroDuration ~/ 60).toString(),
    );

    final int? customMinutes = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title:
            Text(_isBreakMode ? "Atur Durasi Istirahat" : "Atur Durasi Fokus"),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: "Durasi (Menit)",
            hintText: "Contoh: 45",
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
              if (val != null && val >= 1 && val <= 180) {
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

    if (customMinutes != null) {
      final int newSec = customMinutes * 60;
      _timer?.cancel();
      setState(() {
        if (_isBreakMode) {
          _breakDurationSec = newSec;
        } else {
          _focusDurationSec = newSec;
        }
        _isTimerRunning = false;
        _endEpoch = 0;
        _pomodoroDuration = newSec;
        _pomodoroSeconds = newSec;
      });

      await widget.deskService.updatePomodoroState(
        state: 'idle',
        durationSec: newSec,
        remainingSec: newSec,
        endEpoch: 0,
        soundAlert: false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = (_pomodoroSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_pomodoroSeconds % 60).toString().padLeft(2, '0');

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Text(
              "Pomodoro Focus Timer",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              "Sinkron dengan layar OLED 0.96\" & Buzzer",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment<bool>(
                  value: false,
                  label: Text("Fokus (${_focusDurationSec ~/ 60}m)"),
                  icon: const Icon(Icons.timer_outlined, size: 18),
                ),
                ButtonSegment<bool>(
                  value: true,
                  label: Text("Istirahat (${_breakDurationSec ~/ 60}m)"),
                  icon: const Icon(Icons.coffee_outlined, size: 18),
                ),
              ],
              selected: {_isBreakMode},
              onSelectionChanged: widget.isOnline
                  ? (Set<bool> selection) =>
                      _switchPomodoroMode(selection.first)
                  : null,
            ),
            const SizedBox(height: 20),
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: (widget.isOnline && !_isTimerRunning)
                  ? _showCustomDurationDialog
                  : null,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "$minutes:$seconds",
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        color: _isBreakMode ? Colors.teal.shade700 : null,
                      ),
                    ),
                    if (widget.isOnline && !_isTimerRunning) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.edit_outlined,
                          size: 20, color: Colors.grey.shade600),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: widget.isOnline ? _togglePomodoro : null,
                  icon: Icon(_isTimerRunning ? Icons.pause : Icons.play_arrow),
                  label: Text(_isTimerRunning
                      ? "Jeda"
                      : (_isBreakMode ? "Mulai Istirahat" : "Mulai Fokus")),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: widget.isOnline ? _resetPomodoro : null,
                  icon: const Icon(Icons.refresh),
                  label: const Text("Reset"),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}