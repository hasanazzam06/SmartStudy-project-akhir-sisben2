import 'package:material_ui/material_ui.dart';

class LedPreset {
  final String name;
  final Color color;
  final IconData icon;

  const LedPreset({
    required this.name,
    required this.color,
    required this.icon,
  });
}

class LedColorControlCard extends StatefulWidget {
  final bool isOnline;
  final bool isAutoUrgencyMode;
  final Color selectedColor;
  final double brightness;
  final ValueChanged<bool> onAutoModeChanged;
  final ValueChanged<Color> onColorChanged;
  final ValueChanged<double> onBrightnessChanged;

  const LedColorControlCard({
    super.key,
    required this.isOnline,
    required this.isAutoUrgencyMode,
    required this.selectedColor,
    required this.brightness,
    required this.onAutoModeChanged,
    required this.onColorChanged,
    required this.onBrightnessChanged,
  });

  @override
  State<LedColorControlCard> createState() => _LedColorControlCardState();
}

class _LedColorControlCardState extends State<LedColorControlCard> {
  static const List<LedPreset> _presets = [
    LedPreset(name: "Cool White", color: Color(0xFFFFFFFF), icon: Icons.wb_sunny),
    LedPreset(name: "Warm Baca", color: Color(0xFFFF7800), icon: Icons.menu_book),     // Lebih pekat, kurangi biru
    LedPreset(name: "Fokus Biru", color: Color(0xFF0022FF), icon: Icons.psychology),   // R=0 agar tidak pucat
    LedPreset(name: "Santai Hijau", color: Color(0xFF00FF1A), icon: Icons.spa),        // R=0, B rendah
    LedPreset(name: "Ungu Malam", color: Color(0xFF9D00FF), icon: Icons.nights_stay),  // G=0 wajib agar ungu pekat
    LedPreset(name: "Cyan Segar", color: Color(0xFF00FFFF), icon: Icons.water_drop),   // R=0 murni
    LedPreset(name: "Sunset Oranye", color: Color(0xFFFF3300), icon: Icons.wb_twilight),
    LedPreset(name: "Pink Neon", color: Color(0xFFFF0066), icon: Icons.auto_awesome),  // G=0 agar pink tajam
  ];

  // 0 = Preset, 1 = Spektrum Bebas, 2 = Slider RGB (0-255)
  int _pickerTab = 0;

  @override
  Widget build(BuildContext context) {
    final r = widget.selectedColor.red;
    final g = widget.selectedColor.green;
    final b = widget.selectedColor.blue;

    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header & Saklar Mode Otomatis
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Lampu Belajar WS2812B",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                Switch(
                  value: widget.isAutoUrgencyMode,
                  onChanged: widget.isOnline ? widget.onAutoModeChanged : null,
                ),
              ],
            ),
            Text(
              widget.isAutoUrgencyMode
                  ? "Mode Otomatis: Warna mengikuti urgensi deadline tugas"
                  : "Mode Manual: Bebas atur warna RGB (0–255)",
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const Divider(height: 24),

            // Pratinjau Warna Aktif & Nilai RGB untuk ESP32
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: widget.isAutoUrgencyMode
                          ? Colors.amber
                          : widget.selectedColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26, width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: widget.selectedColor.withOpacity(0.4),
                          blurRadius: 8,
                        )
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isAutoUrgencyMode
                              ? "Output: Dikendalikan Algoritma Deadline"
                              : "Output RGB: ($r, $g, $b)",
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          "Kecerahan: ${widget.brightness.round()}%",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Pemilih Mode Kontrol Warna (Segmented Button)
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text("Preset"), icon: Icon(Icons.palette_outlined, size: 16)),
                  ButtonSegment(value: 1, label: Text("Spektrum"), icon: Icon(Icons.gradient, size: 16)),
                  ButtonSegment(value: 2, label: Text("RGB 0-255"), icon: Icon(Icons.tune, size: 16)),
                ],
                selected: {_pickerTab},
                onSelectionChanged: widget.isOnline
                    ? (newSelection) => setState(() => _pickerTab = newSelection.first)
                    : null,
              ),
            ),
            const SizedBox(height: 16),

            // Konten Dinamis Berdasarkan Mode yang Dipilih
            if (_pickerTab == 0) _buildPresetGrid(),
            if (_pickerTab == 1) _buildHueSpectrumSlider(),
            if (_pickerTab == 2) _buildRgbSliders(r, g, b),

            const Divider(height: 24),

            // Slider Kecerahan Global
            Row(
              children: [
                const Icon(Icons.brightness_low, size: 20),
                Expanded(
                  child: Slider(
                    value: widget.brightness,
                    min: 5,
                    max: 100,
                    divisions: 19,
                    label: "${widget.brightness.round()}%",
                    onChanged: widget.isOnline ? widget.onBrightnessChanged : null,
                  ),
                ),
                const Icon(Icons.brightness_high, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }

  
// MODE 1: Grid Preset Warna Lengkap (Bebas dari bug ChoiceChip/MaterialLocalizations)
  Widget _buildPresetGrid() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _presets.map((preset) {
        final isSelected =
            !widget.isAutoUrgencyMode && widget.selectedColor.value == preset.color.value;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: widget.isOnline
                ? () {
                    widget.onAutoModeChanged(false);
                    widget.onColorChanged(preset.color);
                  }
                : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? Theme.of(context).colorScheme.primaryContainer
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : Colors.grey.shade300,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: preset.color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26, width: 0.8),
                    ),
                    child: Icon(
                      preset.icon,
                      size: 12,
                      color: preset.color.computeLuminance() > 0.5
                          ? Colors.black87
                          : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    preset.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      color: isSelected
                          ? Theme.of(context).colorScheme.onPrimaryContainer
                          : Colors.black87,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
  // MODE 2: Bilah Spektrum Warna Bebas (Hue 0 - 360 derajat)
  Widget _buildHueSpectrumSlider() {
    final hsv = HSVColor.fromColor(widget.selectedColor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text("Geser Spektrum Warna:", style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        Container(
          height: 24,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              colors: [
                Color(0xFFFF0000), // Merah
                Color(0xFFFFFF00), // Kuning
                Color(0xFF00FF00), // Hijau
                Color(0xFF00FFFF), // Cyan
                Color(0xFF0000FF), // Biru
                Color(0xFFFF00FF), // Magenta
                Color(0xFFFF0000), // Kembali ke Merah
              ],
            ),
          ),
        ),
        Slider(
          value: hsv.hue,
          min: 0,
          max: 360,
          activeColor: widget.selectedColor,
          onChanged: widget.isOnline
              ? (newHue) {
                  widget.onAutoModeChanged(false);
                  final newColor = HSVColor.fromAHSV(1.0, newHue, 1.0, 1.0).toColor();
                  widget.onColorChanged(newColor);
                }
              : null,
        ),
      ],
    );
  }

  // MODE 3: 3 Slider Presisi Kanal Red, Green, Blue (0 - 255)
  Widget _buildRgbSliders(int r, int g, int b) {
    return Column(
      children: [
        _buildSingleChannelSlider("Red (R)", r, Colors.red, (val) {
          widget.onAutoModeChanged(false);
          widget.onColorChanged(Color.fromARGB(255, val.round(), g, b));
        }),
        _buildSingleChannelSlider("Green (G)", g, Colors.green, (val) {
          widget.onAutoModeChanged(false);
          widget.onColorChanged(Color.fromARGB(255, r, val.round(), b));
        }),
        _buildSingleChannelSlider("Blue (B)", b, Colors.blue, (val) {
          widget.onAutoModeChanged(false);
          widget.onColorChanged(Color.fromARGB(255, r, g, val.round()));
        }),
      ],
    );
  }

  Widget _buildSingleChannelSlider(
    String label,
    int value,
    Color activeColor,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 65,
          child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 255,
            activeColor: activeColor,
            onChanged: widget.isOnline ? onChanged : null,
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            value.toString(),
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}