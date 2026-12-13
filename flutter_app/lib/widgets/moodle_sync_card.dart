import 'package:material_ui/material_ui.dart';

class MoodleSyncCard extends StatelessWidget {
  final TextEditingController controller;
  final String savedUrl;
  final String syncStatus;
  final String syncError;
  final VoidCallback onSyncPressed;

  const MoodleSyncCard({
    super.key,
    required this.controller,
    required this.savedUrl,
    required this.syncStatus,
    required this.syncError,
    required this.onSyncPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Integrasi Kalender Moodle (.ics)",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              "Tempel tautan Calendar Export dari Moodle. URL akan disimpan ke memori NVS ESP32.",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),

            // Kotak Info: Selalu menampilkan link terakhir di Firebase secara real-time
            if (savedUrl.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.link, size: 16, color: Colors.blue.shade800),
                        const SizedBox(width: 6),
                        Text(
                          "URL Aktif di ESP32 Saat Ini:",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      savedUrl,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.blue.shade800,
                      ),
                    ),
                  ],
                ),
              ),

            // Input Edit (Bebas diketik tanpa tertimpa stream 1.5 detik)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final isModified =
                    savedUrl.isNotEmpty && value.text.trim() != savedUrl;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      maxLines: 2,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: "Edit URL Kalender Moodle (.ics)",
                        suffixIcon: isModified
                            ? IconButton(
                                tooltip: "Kembalikan ke URL aktif",
                                icon: const Icon(Icons.undo),
                                onPressed: () => controller.text = savedUrl,
                              )
                            : null,
                      ),
                    ),
                    if (isModified)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          "• Perubahan belum disimpan ke ESP32",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),

            const SizedBox(height: 12),
            if (syncStatus == 'failed' && syncError.isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "Gagal: $syncError",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.red.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: syncStatus == 'syncing' ? null : onSyncPressed,
                icon: syncStatus == 'syncing'
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_upload),
                label: Text(
                  syncStatus == 'syncing'
                      ? "Menyinkronkan Jadwal..."
                      : "Simpan ke ESP32 & Sinkronkan",
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}