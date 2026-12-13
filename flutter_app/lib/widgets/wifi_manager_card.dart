import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';

class WifiNetwork {
  final String ssid;
  final int rssi;
  final bool isSecured;

  const WifiNetwork({
    required this.ssid,
    required this.rssi,
    this.isSecured = true,
  });
}

class WifiManagerCard extends StatefulWidget {
  final String currentSsid;
  final int currentRssi;
  final bool isConnected;
  final Function(String ssid, String password) onConnectWifi;

  const WifiManagerCard({
    super.key,
    required this.currentSsid,
    required this.currentRssi,
    required this.isConnected,
    required this.onConnectWifi,
  });

  @override
  State<WifiManagerCard> createState() => _WifiManagerCardState();
}

class _WifiManagerCardState extends State<WifiManagerCard> {
  final DatabaseReference _wifiMgrRef =
      FirebaseDatabase.instance.ref('device_01/wifi_mgr');
  StreamSubscription<DatabaseEvent>? _wifiSub;

  bool _isScanning = false;
  String? _connectingSsid;
  List<WifiNetwork> _availableNetworks = [];

  @override
  void initState() {
    super.initState();
    _listenWifiScanResults();
  }

  @override
  void dispose() {
    _wifiSub?.cancel();
    super.dispose();
  }

  void _listenWifiScanResults() {
    _wifiSub = _wifiMgrRef.onValue.listen((DatabaseEvent event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data == null || !mounted) return;

      final bool remoteScanning = (data['scan_trigger'] ?? false) as bool;
      // Membaca node 'scan_results' sesuai struktur ESP32 di Firebase
      final rawNetworks = data['scan_results'] ?? data['networks'];
      final List<WifiNetwork> parsedList = [];

      if (rawNetworks is List) {
        for (final item in rawNetworks) {
          if (item is Map) {
            parsedList.add(_parseNetworkItem(item));
          }
        }
      } else if (rawNetworks is Map) {
        rawNetworks.forEach((key, item) {
          if (item is Map) {
            parsedList.add(_parseNetworkItem(item));
          }
        });
      }

      // Urutkan dari sinyal paling kuat (contoh: -47 dBm di atas -56 dBm)
      parsedList.sort((a, b) => b.rssi.compareTo(a.rssi));

      setState(() {
        _isScanning = remoteScanning;
        if (parsedList.isNotEmpty) {
          _availableNetworks = parsedList;
        }
      });
    });
  }

  WifiNetwork _parseNetworkItem(Map<dynamic, dynamic> map) {
    final ssid = (map['ssid'] ?? 'Hidden Network').toString();
    final rawRssi = map['rssi'] ?? -90;
    final int rssi = rawRssi is int
        ? rawRssi
        : (int.tryParse(rawRssi.toString()) ?? -90);

    // Membaca key 'sec' (true/false) sesuai output ESP32 Anda
    final bool isSecured =
        (map['sec'] ?? map['is_secured'] ?? true) == true;

    return WifiNetwork(
      ssid: ssid,
      rssi: rssi,
      isSecured: isSecured,
    );
  }

  // Memicu ESP32 melakukan WiFi.scanNetworks()
  Future<void> _triggerEspWifiScan() async {
    if (!widget.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("ESP32 sedang Offline, tidak dapat memindai Wi-Fi."),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _isScanning = true);
    await _wifiMgrRef.update({'scan_trigger': true});

    // Pengaman timeout 12 detik jika ESP32 gagal mereset scan_trigger
    Future.delayed(const Duration(seconds: 12), () {
      if (mounted && _isScanning) {
        setState(() => _isScanning = false);
      }
    });
  }

  void _showWifiLoginDialog(WifiNetwork network) {
    final passwordController = TextEditingController();
    bool obscurePassword = true;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  const Icon(Icons.wifi_lock, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      network.ssid,
                      style: const TextStyle(fontSize: 17),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Kekuatan Sinyal: ${network.rssi} dBm",
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 16),
                  if (network.isSecured)
                    TextField(
                      controller: passwordController,
                      obscureText: obscurePassword,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: "Password Wi-Fi",
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(
                            obscurePassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                          onPressed: () {
                            setDialogState(() {
                              obscurePassword = !obscurePassword;
                            });
                          },
                        ),
                      ),
                    )
                  else
                    const Text(
                      "Jaringan ini terbuka (tanpa kata sandi).",
                      style: TextStyle(fontSize: 13),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text("Batal"),
                ),
                FilledButton(
                  onPressed: () {
                    final pwd = passwordController.text;
                    Navigator.pop(ctx);
                    _connectToSelectedWifi(network.ssid, pwd);
                  },
                  child: const Text("Hubungkan"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _connectToSelectedWifi(String ssid, String password) async {
    setState(() => _connectingSsid = ssid);
    await widget.onConnectWifi(ssid, password);
    if (!mounted) return;
    setState(() => _connectingSsid = null);
  }

  IconData _getSignalIcon(int rssi) {
    if (rssi >= -60) return Icons.wifi;
    if (rssi >= -75) return Icons.wifi_2_bar;
    return Icons.wifi_1_bar;
  }

  @override
  Widget build(BuildContext context) {
    // Jika hasil scan belum ada di Firebase, tampilkan minimal jaringan yang sedang aktif
    final displayList = _availableNetworks.isNotEmpty
        ? _availableNetworks
        : (widget.currentSsid.isNotEmpty && widget.currentSsid != '-'
            ? [
                WifiNetwork(
                  ssid: widget.currentSsid,
                  rssi: widget.currentRssi,
                  isSecured: true,
                )
              ]
            : <WifiNetwork>[]);

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                    Icon(Icons.wifi_find, size: 22),
                    SizedBox(width: 8),
                    Text(
                      "Konfigurasi Wi-Fi ESP32",
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                FilledButton.tonalIcon(
                  onPressed: _isScanning ? null : _triggerEspWifiScan,
                  icon: _isScanning
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: Text(_isScanning ? "Memindai..." : "Scan"),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              "Pilih jaringan Wi-Fi 2.4 GHz yang terdeteksi di sekitar ESP32.",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Divider(height: 20),

            if (displayList.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    "Belum ada data jaringan. Tekan 'Scan' untuk memindai.",
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: displayList.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final wifi = displayList[index];
                  final isCurrent =
                      widget.isConnected && wifi.ssid == widget.currentSsid;
                  final isConnecting = _connectingSsid == wifi.ssid;

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      _getSignalIcon(wifi.rssi),
                      color: isCurrent ? Colors.green.shade700 : Colors.blueGrey,
                    ),
                    title: Text(
                      wifi.ssid,
                      style: TextStyle(
                        fontWeight:
                            isCurrent ? FontWeight.bold : FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      isCurrent
                          ? "Terhubung (${wifi.rssi} dBm)"
                          : "${wifi.rssi} dBm • ${wifi.isSecured ? 'WPA2' : 'Open'}",
                      style: TextStyle(
                        fontSize: 12,
                        color: isCurrent
                            ? Colors.green.shade700
                            : Colors.grey.shade600,
                      ),
                    ),
                    trailing: isConnecting
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : (isCurrent
                            ? Icon(Icons.check_circle,
                                color: Colors.green.shade700, size: 20)
                            : Icon(
                                wifi.isSecured
                                    ? Icons.lock_outline
                                    : Icons.chevron_right,
                                size: 18,
                                color: Colors.grey,
                              )),
                    onTap: isConnecting
                        ? null
                        : () => _showWifiLoginDialog(wifi),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}