#ifndef CONFIG_H
#define CONFIG_H

#include <Arduino.h>
#include <Preferences.h>
#include <FastLED.h>
#include <Adafruit_SSD1306.h>
#include "secrets.h"

// Pinout ESP32
#define PIN_LED_WS2812   18
#define PIN_BUZZER       19
#define PIN_OLED_SDA     21
#define PIN_OLED_SCL     22
#define PIN_BUTTON       15

// Konstanta Hardware & Sistem
#define NUM_LEDS         30
#define SCREEN_WIDTH     128
#define SCREEN_HEIGHT    64
#define OLED_ADDR        0x3C
#define FW_VERSION       "v1.0.1"
#define NTP_SERVER       "pool.ntp.org"
#define GMT_OFFSET_SEC   25200
#define DAYLIGHT_OFFSET  0
#define WDT_TIMEOUT_SEC  25
#define MAX_TASKS        25

// Nada Buzzer
#define NOTE_C5  523
#define NOTE_D5  587
#define NOTE_E5  659
#define NOTE_F5  698
#define NOTE_G5  784
#define NOTE_A5  880
#define NOTE_B5  988
#define NOTE_C6  1047
#define NOTE_REST 0

struct TaskItem {
  char uid[9];
  char title[49];
  char course[33];
  uint32_t deadlineEpoch;
  bool isDone;
};

struct SystemState {
  // LED
  bool ledAutoMode = true;
  uint8_t ledR = 245, ledG = 158, ledB = 11;
  uint8_t ledBrightness = 204;

  // Pomodoro & Buzzer
  bool muteBuzzer = false;
  String pomoState = "idle";
  uint32_t pomoRemainingSec = 1500;
  uint32_t pomoEndEpoch = 0;
  bool pomoSoundAlert = false;
  unsigned long pomoSyncMillis = 0;
  bool localPomoFinished = false;
  bool pushPomoDoneToFirebase = false;

  // Moodle & Sync
  String icsUrl = DEFAULT_ICS_URL;
  uint32_t criticalSec = 10800;
  bool syncNowTrigger = false;
  uint32_t lastSyncEpoch = 0;

  // Wi-Fi Manager & OTA
  bool wifiScanTrigger = false;
  bool wifiConnectTrigger = false;
  String newSsid = "";
  String newPass = "";
  bool otaTrigger = false;
  String otaBinUrl = "";
  String otaTargetVer = "";
  bool isOtaRunning = false;
  String otaOverlayLine1 = "";
  String otaOverlayLine2 = "";

  // Sinkronisasi Tombol & UI
  bool pushMuteToFirebase = false;
  bool isSyncingIcs = false;
  String syncStatusBanner = "";
  unsigned long syncBannerUntilMs = 0;

  // Power Management
  bool sleepNowTrigger = false;
  bool manualWakeOverride = false;
};

// Deklarasi extern (variabel asli diinisialisasi di file .ino)
extern TaskItem taskList[MAX_TASKS];
extern int taskCount;
extern SystemState sys;
extern String currentFwVersion;
extern SemaphoreHandle_t stateMutex;
extern Preferences prefs;
extern Adafruit_SSD1306 display;
extern CRGB leds[NUM_LEDS];
extern bool isApFallbackMode;

#endif