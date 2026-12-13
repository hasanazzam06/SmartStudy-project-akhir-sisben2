import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';

// enum OtaStepStatus {
//   idle,
//   sendingToDatabase,
//   waitingEspReboot,
//   completed,
//   error,
// }
enum OtaStepStatus {
  idle,
  pending,
  downloading,
  success,
  failed,
}

class OtaFirmwareCard extends StatefulWidget {
  final bool isOnline;
  final String currentVersion;
  final ValueChanged<String> onVersionUpdated;

  const OtaFirmwareCard({
    super.key,
    required this.isOnline,
    required this.currentVersion,
    required this.onVersionUpdated,
  });

  @override
  State<OtaFirmwareCard> createState() => _OtaFirmwareCardState();
}

class _OtaFirmwareCardState extends State<OtaFirmwareCard> {
  final TextEditingController _targetVersionController =
      TextEditingController(text: "v1.0.1");
  final TextEditingController _binUrlController = TextEditingController();

  final DatabaseReference _otaRef =
      FirebaseDatabase.instance.ref('device_01/ota');
  StreamSubscription<DatabaseEvent>? _otaSub;

  OtaStepStatus _stepStatus = OtaStepStatus.idle;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _listenOtaStatus();
  }

  @override
  void dispose() {
    _otaSub?.cancel();
    _targetVersionController.dispose();
    _binUrlController.dispose();
    super.dispose();
  }

  // Mendengarkan status real-time di node device_01/ota
  // void _listenOtaStatus() {
  //   _otaSub = _otaRef.onValue.listen((DatabaseEvent event) {
  //     final data = event.snapshot.value as Map<dynamic, dynamic>?;
  //     if (data == null || !mounted) return;

  //     final bool trigger = (data['trigger'] ?? false) as bool;
  //     final String targetVer = (data['target_version'] ?? '').toString();
  //     final String remoteUrl = (data['bin_url'] ?? '').toString();

  //     setState(() {
  //       // Sinkronkan URL yang tersimpan di Firebase jika form masih kosong
  //       if (_binUrlController.text.isEmpty && remoteUrl.isNotEmpty) {
  //         _binUrlController.text = remoteUrl;
  //       }

  //       // Jika trigger masih aktif saat app baru dibuka, tampilkan status menunggu
  //       if (trigger && _stepStatus == OtaStepStatus.idle) {
  //         _stepStatus = OtaStepStatus.waitingEspReboot;
  //         if (targetVer.isNotEmpty) {
  //           _targetVersionController.text = targetVer;
  //         }
  //       }

  //       // Jika sebelumnya menunggu ESP32 dan kini trigger di-reset false oleh ESP32
  //       if (_stepStatus == OtaStepStatus.waitingEspReboot && !trigger) {
  //         _stepStatus = OtaStepStatus.completed;
  //         if (targetVer.isNotEmpty) {
  //           widget.onVersionUpdated(targetVer);
  //         }
  //         ScaffoldMessenger.of(context).showSnackBar(
  //           SnackBar(
  //             content: Text(
  //               "ESP32 selesai memperbarui firmware ke $targetVer!",
  //             ),
  //             backgroundColor: Colors.green.shade700,
  //           ),
  //         );
  //       }
  //     });
  //   });
  // }
  void _listenOtaStatus() {
    _otaSub = _otaRef.onValue.listen((DatabaseEvent event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null || !mounted) return;

      final String remoteStatus = (data['status'] ?? 'idle').toString();
      final String remoteError = (data['error_msg'] ?? '').toString();
      final String targetVer = (data['target_version'] ?? '').toString();
      final String remoteUrl = (data['bin_url'] ?? '').toString();

      setState(() {
        if (_binUrlController.text.isEmpty && remoteUrl.isNotEmpty) {
          _binUrlController.text = remoteUrl;
        }

        switch (remoteStatus) {
          case 'pending':
            _stepStatus = OtaStepStatus.pending;
            _errorMessage = null;
            if (targetVer.isNotEmpty) _targetVersionController.text = targetVer;
            break;

          case 'downloading':
            _stepStatus = OtaStepStatus.downloading;
            _errorMessage = null;
            break;

          case 'success':
            if (_stepStatus != OtaStepStatus.success) {
              _stepStatus = OtaStepStatus.success;
              if (targetVer.isNotEmpty) {
                widget.onVersionUpdated(targetVer);
              }
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    "Pembaruan berhasil ($targetVer), perangkat sedang restart...",
                  ),
                  backgroundColor: Colors.green.shade700,
                ),
              );
              // Reset status di Firebase kembali ke 'idle'
              _otaRef.update({'status': 'idle', 'trigger': false});
            }
            break;

          case 'failed':
            if (_stepStatus != OtaStepStatus.failed) {
              _stepStatus = OtaStepStatus.failed;
              _errorMessage = remoteError.isNotEmpty
                  ? remoteError
                  : "Pembaruan firmware gagal di ESP32.";
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("OTA Gagal: $_errorMessage"),
                  backgroundColor: Colors.red.shade700,
                ),
              );
            }
            break;

          default:
            // Jika status kembali 'idle' dari ESP32 saat sedang pending/downloading
            if (_stepStatus == OtaStepStatus.pending ||
                _stepStatus == OtaStepStatus.downloading) {
              _stepStatus = OtaStepStatus.idle;
            }
            break;
        }
      });
    });
  }

  // Validasi format URL sebelum dikirim ke Firebase
  bool _isValidUrl(String url) {
    final uri = Uri.tryParse(url);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  // Mengirim bin_url, target_version, dan trigger: true ke Firebase RTDB
  // Future<void> _submitOtaToFirebase() async {
  //   final url = _binUrlController.text.trim();
  //   final newVer = _targetVersionController.text.trim().isEmpty
  //       ? "v1.0.1"
  //       : _targetVersionController.text.trim();

  //   if (!_isValidUrl(url)) {
  //     setState(() {
  //       _stepStatus = OtaStepStatus.error;
  //       _errorMessage =
  //           "URL tidak valid. Pastikan diawali http:// atau https://";
  //     });
  //     return;
  //   }

  //   setState(() {
  //     _stepStatus = OtaStepStatus.sendingToDatabase;
  //     _errorMessage = null;
  //   });

  //   try {
  //     await _otaRef.update({
  //       'bin_url': url,
  //       'target_version': newVer,
  //       'trigger': true,
  //     });

  //     if (!mounted) return;
  //     setState(() {
  //       _stepStatus = OtaStepStatus.waitingEspReboot;
  //     });

  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(
  //           "Trigger OTA ($newVer) terkirim ke Firebase! Menunggu ESP32...",
  //         ),
  //         backgroundColor: Colors.blue.shade700,
  //       ),
  //     );
  //   } catch (e) {
  //     if (!mounted) return;
  //     setState(() {
  //       _stepStatus = OtaStepStatus.error;
  //       _errorMessage = "Gagal menulis ke Firebase: $e";
  //     });
  //   }
  // }

  Future<void> _submitOtaToFirebase() async {
    final url = _binUrlController.text.trim();
    final newVer = _targetVersionController.text.trim().isEmpty
        ? "v1.0.1"
        : _targetVersionController.text.trim();

    if (!_isValidUrl(url)) {
      setState(() {
        _stepStatus = OtaStepStatus.failed;
        _errorMessage =
            "URL tidak valid. Pastikan diawali http:// atau https://";
      });
      return;
    }

    setState(() {
      _stepStatus = OtaStepStatus.pending;
      _errorMessage = null;
    });

    try {
      // Kirim seluruh parameter secara atomik dalam satu update()
      await _otaRef.update({
        'bin_url': url,
        'target_version': newVer,
        'status': 'pending',
        'error_msg': '',
        'trigger': true,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _stepStatus = OtaStepStatus.failed;
        _errorMessage = "Gagal menulis ke Firebase: $e";
      });
    }
  }

  Future<void> _cancelPendingOta() async {
    try {
      await _otaRef.update({
        'trigger': false,
        'status': 'idle',
      });
      if (!mounted) return;
      setState(() => _stepStatus = OtaStepStatus.idle);
    } catch (_) {}
  }

  String _getStatusDescription() {
    switch (_stepStatus) {
      case OtaStepStatus.pending:
        return "Menunggu ESP32 merespons perintah OTA...";
      case OtaStepStatus.downloading:
        return "Sedang mengunduh & memasang pembaruan firmware di ESP32...";
      case OtaStepStatus.success:
        return "Pembaruan berhasil! Perangkat sedang restart...";
      case OtaStepStatus.failed:
        return _errorMessage ?? "Terjadi kesalahan saat memproses OTA.";
      case OtaStepStatus.idle:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBusy = _stepStatus == OtaStepStatus.pending || _stepStatus == OtaStepStatus.downloading;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header & Badge Versi Aktif di ESP32
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.cloud_sync_outlined, size: 22),
                    SizedBox(width: 8),
                    Text(
                      "Cloud OTA Update (Firebase)",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.currentVersion,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "Tempel tautan langsung file firmware (.bin) dari GitHub Releases atau server lokal untuk memicu pembaruan ESP32.",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Divider(height: 24),

            // Input Tag Versi Baru
            TextField(
              controller: _targetVersionController,
              enabled: !isBusy,
              decoration: const InputDecoration(
                labelText: "Label Versi Firmware Baru",
                hintText: "Contoh: v1.0.1",
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),

            // Input URL File .bin
            TextField(
              controller: _binUrlController,
              enabled: !isBusy,
              keyboardType: TextInputType.url,
              maxLines: 2,
              minLines: 1,
              decoration: InputDecoration(
                labelText: "Direct URL File Firmware (.bin)",
                hintText: "https://github.com/.../releases/download/v1.0.1/firmware.bin",
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.link),
                suffixIcon: (_binUrlController.text.isNotEmpty && !isBusy)
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          setState(() {
                            _binUrlController.clear();
                            if (_stepStatus == OtaStepStatus.failed) {
                              _stepStatus = OtaStepStatus.idle;
                            }
                          });
                        },
                      )
                    : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),

            // Indikator Progres / Status Firebase
            if (_stepStatus != OtaStepStatus.idle) ...[
              if (isBusy)
                LinearProgressIndicator(
                  borderRadius: BorderRadius.circular(4),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _getStatusDescription(),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: _stepStatus == OtaStepStatus.failed
                            ? Colors.red.shade700
                            : (_stepStatus == OtaStepStatus.success
                                ? Colors.green.shade700
                                : Colors.blue.shade800),
                      ),
                    ),
                  ),
                  if (_stepStatus == OtaStepStatus.pending)
                    TextButton(
                      onPressed: _cancelPendingOta,
                      child: const Text("Batalkan"),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],

            // Tombol Submit ke Firebase
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: (_binUrlController.text.trim().isNotEmpty && !isBusy)
                    ? _submitOtaToFirebase
                    : null,
                icon: const Icon(Icons.send_to_mobile),
                label: const Text("Submit & Trigger ESP32 via Firebase"),
              ),
            ),

            if (!widget.isOnline)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  "ℹ️ Catatan: Perintah tetap bisa dikirim ke antrean Firebase, dan akan dieksekusi ESP32 saat kembali Online.",
                  style: TextStyle(fontSize: 11, color: Colors.orange.shade800),
                ),
              ),
          ],
        ),
      ),
    );
  }
}