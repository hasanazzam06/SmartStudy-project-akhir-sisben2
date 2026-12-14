# Smart Study Desk — Sistem Monitoring Tugas Akademik & Pomodoro Berbasis IoT

**Smart Study Desk** adalah perangkat asisten meja belajar berbasis mikrokontroler **ESP32** yang terintegrasi secara *real-time* dengan kalender akademik **Moodle (EMAS3 UI)** melalui parsing berkas `.ics`, **Firebase Realtime Database**, serta aplikasi pendamping lintas platform berbasis **Flutter**.

Sistem ini dirancang untuk memvisualisasikan urgensi tenggat waktu (*deadline*) tugas secara ambien menggunakan indikator pencahayaan RGB adaptif, layar informasi OLED, peringatan audio buzzer, dan fitur pengatur fokus **Pomodoro Timer** tanpa membebani pelajar dengan notifikasi ponsel yang mengganggu.

---

## Fitur Utama

* **Sinkronisasi Kalender Akademik Otomatis (`.ics` Parser):** Mengunduh dan mem-parsing jadwal tenggat tugas secara langsung dari tautan kalender Moodle/EMAS3 UI menggunakan `WiFiClientSecure`.
* **Indikator Visual Ambien Adaptif (WS2812B):** Mengubah warna pencahayaan meja secara otomatis berdasarkan tingkat kedekatan *deadline* tugas (hijau untuk aman, kuning/oranye untuk mendekati tenggat, merah berkedip untuk kondisi kritis), atau dapat diatur secara manual via aplikasi.
* **Layar Status Lokal (OLED 0.96" I2C):** Menampilkan ringkasan nama tugas terdekat, sisa waktu hitung mundur (*countdown*), status koneksi Wi-Fi/sinkronisasi, serta waktu sesi Pomodoro aktif.
* **Pomodoro Timer Terintegrasi:** Mendukung kontrol sesi fokus dan istirahat dua arah antara tombol fisik pada perangkat maupun aplikasi mobile dengan notifikasi audio buzzer.
* **Arsitektur Firmware Dual-Core FreeRTOS:** Memisahkan pemrosesan jaringan/TLS (`Core 0`) dan pembaruan antarmuka OLED/LED (`Core 1`) dengan proteksi *mutex* (`stateMutex`) sehingga animasi tetap mulus bebas *blocking*.
* **Manajemen Daya & Pembaruan Jarak Jauh:** Mendukung mode hemat daya *Deep Sleep* (otomatis maupun manual), mode *Access Point (AP)* cadangan untuk konfigurasi Wi-Fi, penyimpanan konfigurasi lokal (*NVS Preferences*), serta **Cloud OTA Update** melalui GitHub Releases.

---

## Arsitektur Sistem & Struktur Repositori

```text
SmartStudy-project-akhir-sisben2/
├── docs/
│   ├── Schematic_Electronic.png      # Skematik rangkaian elektronika (EasyEDA)
│   ├── Wokwi_simulasion.png        # Tangkapan layar simulasi rangkaian Wokwi
│   ├── Diagram.json                # File konfigurasi rangkaian simulasi Wokwi
│   ├── Realtime_Database.json      # Contoh struktur node Firebase Realtime Database
│   ├── demo_calendar.ics           # Contoh berkas kalender akademik Moodle (.ics)
│   ├── app_1_tugas.png             # Tangkapan layar dashboard tugas & countdown
│   ├── app_2_lampu.png             # Tangkapan layar kontrol lampu WS2812B
│   ├── app_3_pomodoro.png          # Tangkapan layar Pomodoro timer & Deep Sleep
│   ├── app_4_moodle.png            # Tangkapan layar integrasi kalender Moodle
│   └── app_5_ota.png               # Tangkapan layar konfigurasi Wi-Fi & Cloud OTA
│   └── app_5_ota.png               # Tangkapan layar konfigurasi Wi-Fi & Cloud OTA
├── firmware_esp32/
│   ├── firmware_esp32.ino          # Entry point & inisialisasi task FreeRTOS
│   ├── config.h                    # Definisi pin GPIO, konstanta LED, & parameter sistem
│   ├── secrets_example.h           # Template kredensial Wi-Fi & Firebase
│   ├── moodle_sync.cpp / .h        # Modul pengunduh & parser kalender .ics
│   ├── network_manager.cpp / .h    # Manajemen Wi-Fi, NTP, Firebase RTDB, & OTA Update
│   ├── ui_hardware.cpp / .h        # Kontrol layar OLED SSD1306, LED WS2812B, Buzzer, & Tombol
│   └── utils.cpp / .h              # Fungsi pembantu konversi waktu epoch & manajemen NVS
└── flutter_app/
    ├── lib/                        # Source code aplikasi mobile (Models, Screens, Services, Widgets)
    └── pubspec.yaml                # Daftar dependensi paket Flutter
```

---

## Skematik, Simulasi, & Antarmuka Aplikasi

### 1. Skematik Rangkaian Elektronika (EasyEDA)
![Skematik Elektronik Smart Study Desk](docs/Schematic_Electronic.png)

### 2. Simulasi Rangkaian (Wokwi)
![Simulasi Rangkaian Wokwi](docs/Wokwi_simulasion.png)

### 3. Antarmuka Aplikasi Mobile (Flutter)

| Dashboard Tugas & Status | Kontrol Pencahayaan Meja | Pomodoro & Deep Sleep |
| :---: | :---: | :---: |
| <img src="docs/app_1_tugas.png" width="220"/> | <img src="docs/app_2_lampu.png" width="220"/> | <img src="docs/app_3_pomodoro.png" width="220"/> |

| Sinkronisasi Moodle (`.ics`) | Konfigurasi Wi-Fi & OTA |
| :---: | :---: |
| <img src="docs/app_4_moodle.png" width="220"/> | <img src="docs/app_5_ota.png" width="220"/> |

---

## Konfigurasi Pinout ESP32 DevKit V1 (30-Pin)

| Komponen | Designator | Pin Komponen | Pin ESP32 | Keterangan |
| :--- | :---: | :---: | :---: | :--- |
| **OLED 0.96" I2C (SSD1306)** | `OLED1` | `VCC` / `GND` / `SCL` / `SDA` | `3V3` / `GND` / `D22` / `D21` | Antarmuka komunikasi I2C |
| **LED Strip WS2812B (30 LED)** | `U2` | `DIN` | `D18` | Sinyal data digital (disarankan resistor seri 330Ω) |
| **Catu Daya LED Eksternal** | `PSU1` | `+5V` / `GND` | Eksternal `+5V` / `GND` | Catu daya 5V terpisah dengan *common ground* ke ESP32 |
| **Passive Buzzer 5V** | `BUZZER1` | `+` / `-` | `D19` / `GND` | Indikator audio alarm Pomodoro & notifikasi |
| **Push Button Tactile** | `SW1` | Pin 1 / Pin 4 | `D15` / `GND` | Tombol kontrol fisik lokal (*internal pull-up*) |

---

## Panduan Instalasi & Penggunaan

### 1. Persiapan Firebase Realtime Database
1. Buat proyek baru pada [Firebase Console](https://console.firebase.google.com/) dan aktifkan **Realtime Database**.
2. Impor struktur awal basis data menggunakan berkas referensi `docs/Realtime_Database.json`.
3. Salin URL *Realtime Database* proyek Anda.

### 2. Instalasi Firmware ESP32
**Opsi A — Langsung Menggunakan Binary Rilis (Tanpa Kompilasi):**
1. Unduh berkas `SmartStudy-ESP32-v1.0.0-merged.bin` pada halaman [Releases](https://github.com/hasanazzam06/SmartStudy-project-akhir-sisben2/releases/tag/v1.0.0).
2. Lakukan *flashing* ke board ESP32 menggunakan *esptool* atau *ESP Flash Download Tool* pada alamat offset `0x0`.

**Opsi B — Kompilasi dari Source Code (Arduino IDE / PlatformIO):**
1. Masuk ke direktori `firmware_esp32/`, salin berkas `secrets_example.h` menjadi `secrets.h`.
2. Isi kredensial Wi-Fi, URL Firebase Realtime Database, serta tautan ekspor kalender `.ics` Moodle Anda pada `secrets.h`.
3. Pastikan pustaka berikut telah terpasang: `Adafruit GFX`, `Adafruit SSD1306`, `Adafruit NeoPixel`, `ArduinoJson`, dan `Firebase ESP Client`.
4. Kompilasi dan unggah ke board **ESP32 Dev Module**.

### 3. Instalasi Aplikasi Mobile (Android)
1. Unduh berkas `SmartStudy-v1.0.0.apk` dari halaman [Releases](https://github.com/hasanazzam06/SmartStudy-project-akhir-sisben2/releases/tag/v1.0.0) dan pasang pada perangkat Android.
2. *(Opsional untuk pengembangan)* Jalankan `flutter pub get` lalu `flutter run` di dalam direktori `flutter_app/` setelah menambahkan berkas konfigurasi `google-services.json` proyek Firebase Anda.

---

## Lisensi & Kredit
Dikembangkan sebagai Proyek Akhir Mata Kuliah **Sistem Embedded 2** — Fakultas Teknik Universitas Indonesia (2026).