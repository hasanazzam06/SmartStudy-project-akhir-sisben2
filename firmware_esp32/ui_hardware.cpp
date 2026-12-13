#include "ui_hardware.h"
#include "utils.h"
#include <time.h>

struct UiSnapshot {
  uint32_t nowEpoch;
  bool autoMode;
  CRGB manualColor;
  uint8_t brightness;
  bool muted;
  String pomoState;
  uint32_t pomoRemBase;
  uint32_t pomoEndEpoch;
  unsigned long pomoSyncMs;
  bool pomoAlert;
  bool localDone;
  uint32_t critThresholdSec;
  bool syncingNow;
  String bannerText;
  unsigned long bannerUntil;
  bool otaRunning;
  String otaLine1;
  String otaLine2;
  int nearestIdx;
  TaskItem nearestTask;
};

static const int pomoMelody[] = { NOTE_C5, NOTE_E5, NOTE_G5, NOTE_C6, NOTE_REST, NOTE_G5, NOTE_C6 };
static const int pomoDurations[] = { 150, 150, 150, 300, 100, 150, 400 };
static const int critMelody[] = { NOTE_A5, NOTE_C6, NOTE_A5, NOTE_C6, NOTE_REST };
static const int critDurations[] = { 150, 150, 150, 150, 400 };

static bool isBuzzerAttached = false;

static void playOneShotBeep(int freq, int durationMs) {
  ledcAttach(PIN_BUZZER, freq, 8);
  ledcWriteTone(PIN_BUZZER, freq);
  vTaskDelay(pdMS_TO_TICKS(durationMs));
  ledcWriteTone(PIN_BUZZER, 0);
  ledcWrite(PIN_BUZZER, 0);
  ledcDetach(PIN_BUZZER);
  pinMode(PIN_BUZZER, OUTPUT);
  digitalWrite(PIN_BUZZER, LOW);
}

static UiSnapshot captureUiSnapshot() {
  UiSnapshot snap;
  snap.nowEpoch = getCurrentEpoch();

  xSemaphoreTake(stateMutex, portMAX_DELAY);
  snap.autoMode = sys.ledAutoMode;
  snap.manualColor = CRGB(sys.ledR, sys.ledG, sys.ledB);
  snap.brightness = sys.ledBrightness;
  snap.muted = sys.muteBuzzer;
  snap.pomoState = sys.pomoState;
  snap.pomoRemBase = sys.pomoRemainingSec;
  snap.pomoEndEpoch = sys.pomoEndEpoch;
  snap.pomoSyncMs = sys.pomoSyncMillis;
  snap.pomoAlert = sys.pomoSoundAlert;
  snap.localDone = sys.localPomoFinished;
  snap.critThresholdSec = sys.criticalSec;
  snap.syncingNow = sys.isSyncingIcs;
  snap.bannerText = sys.syncStatusBanner;
  snap.bannerUntil = sys.syncBannerUntilMs;
  snap.otaRunning = sys.isOtaRunning;
  snap.otaLine1 = sys.otaOverlayLine1;
  snap.otaLine2 = sys.otaOverlayLine2;

  snap.nearestIdx = -1;
  for (int i = 0; i < taskCount; i++) {
    if (!taskList[i].isDone && taskList[i].deadlineEpoch > snap.nowEpoch) {
      snap.nearestIdx = i;
      snap.nearestTask = taskList[i];
      break;
    }
  }
  xSemaphoreGive(stateMutex);
  return snap;
}

static void handlePhysicalButton(bool &curBtnState, unsigned long &holdDuration, bool &longPressHandled) {
  static bool lastBtnState = HIGH;
  static unsigned long btnPressStartMs = 0;
  static bool isBtnPressed = false;

  curBtnState = digitalRead(PIN_BUTTON);

  if (lastBtnState == HIGH && curBtnState == LOW) {
    btnPressStartMs = millis();
    longPressHandled = false;
    isBtnPressed = true;
  }

  holdDuration = isBtnPressed ? (millis() - btnPressStartMs) : 0;

  if (curBtnState == LOW && isBtnPressed && !longPressHandled) {
    if (holdDuration >= 3500) {
      longPressHandled = true;
      isBtnPressed = false;
      xSemaphoreTake(stateMutex, portMAX_DELAY);
      sys.sleepNowTrigger = true;
      bool isMutedNow = sys.muteBuzzer;
      xSemaphoreGive(stateMutex);

      if (!isMutedNow && !isBuzzerAttached) playOneShotBeep(1200, 150);
    }
  } 
  else if (lastBtnState == LOW && curBtnState == HIGH) {
    if (isBtnPressed && !longPressHandled) {
      if (holdDuration >= 1500) {
        xSemaphoreTake(stateMutex, portMAX_DELAY);
        sys.syncNowTrigger = true;
        sys.isSyncingIcs = true;
        bool isMutedNow = sys.muteBuzzer;
        xSemaphoreGive(stateMutex);

        if (!isMutedNow && !isBuzzerAttached) playOneShotBeep(2500, 80);
      } 
      else if (holdDuration >= 50) {
        xSemaphoreTake(stateMutex, portMAX_DELAY);
        if (sys.localPomoFinished || sys.pomoSoundAlert) {
          sys.localPomoFinished = false;
          sys.pomoSoundAlert = false;
          sys.pomoState = "idle";
          sys.pushPomoDoneToFirebase = true;
        } else {
          sys.muteBuzzer = !sys.muteBuzzer;
          sys.pushMuteToFirebase = true;
        }
        xSemaphoreGive(stateMutex);
      }
    }
    isBtnPressed = false;
  }
  lastBtnState = curBtnState;
}

static void updateLedAndBuzzer(const UiSnapshot &snap, bool isCritical, bool isPomoAlarmActive) {
  static unsigned long lastBlinkMs = 0;
  static bool blinkState = false;
  static CRGB lastAppliedColor = CRGB::Black;
  static uint8_t lastAppliedBrightness = 255;
  static int noteIdx = 0;
  static unsigned long nextNoteMs = 0;

  if (millis() - lastBlinkMs > 500) {
    lastBlinkMs = millis();
    blinkState = !blinkState;
  }

  long diffSec = (snap.nearestIdx != -1) ? ((long)snap.nearestTask.deadlineEpoch - (long)snap.nowEpoch) : 999999;
  CRGB targetColor;
  uint8_t brightness = snap.brightness;
  const int* activeMelody = nullptr;
  const int* activeDurations = nullptr;
  int activeLen = 0;

  if (snap.otaRunning) {
    targetColor = CRGB::Blue;
    brightness = 30;
  } else if (isCritical) {
    targetColor = blinkState ? CRGB::Red : CRGB::Black;
    activeMelody = critMelody;
    activeDurations = critDurations;
    activeLen = 5;
  } else if (isPomoAlarmActive) {
    targetColor = blinkState ? CRGB::Cyan : CRGB::Black;
    activeMelody = pomoMelody;
    activeDurations = pomoDurations;
    activeLen = 7;
  } else if (snap.autoMode) {
    targetColor = (snap.nearestIdx == -1 || diffSec > 86400) ? CRGB(16, 185, 129) : CRGB::Orange;
  } else {
    targetColor = snap.manualColor;
  }

  if (activeMelody != nullptr && !snap.muted) {
    if (!isBuzzerAttached) {
      ledcAttach(PIN_BUZZER, 2000, 8);
      isBuzzerAttached = true;
    }
    if (millis() >= nextNoteMs) {
      int freq = activeMelody[noteIdx];
      int dur = activeDurations[noteIdx];
      if (freq > 0) ledcWriteTone(PIN_BUZZER, freq);
      else { ledcWriteTone(PIN_BUZZER, 0); ledcWrite(PIN_BUZZER, 0); }
      nextNoteMs = millis() + dur;
      noteIdx = (noteIdx + 1) % activeLen;
    }
  } else {
    if (isBuzzerAttached) {
      ledcWriteTone(PIN_BUZZER, 0);
      ledcWrite(PIN_BUZZER, 0);
      ledcDetach(PIN_BUZZER);
      pinMode(PIN_BUZZER, OUTPUT);
      digitalWrite(PIN_BUZZER, LOW);
      isBuzzerAttached = false;
    }
    noteIdx = 0;
    nextNoteMs = 0;
  }

  if (targetColor != lastAppliedColor || brightness != lastAppliedBrightness) {
    FastLED.setBrightness(brightness);
    fill_solid(leds, NUM_LEDS, targetColor);
    FastLED.show();
    lastAppliedColor = targetColor;
    lastAppliedBrightness = brightness;
  }
}

static void renderOledDisplay(const UiSnapshot &snap, bool curBtnState, unsigned long holdDuration, bool longPressHandled,
                              uint32_t pomoDisplayRem, bool isCritical, bool isPomoAlarmActive) {
  display.clearDisplay();
  display.setTextColor(SSD1306_WHITE);

  if (snap.otaRunning) {
    display.drawRect(0, 0, 128, 64, SSD1306_WHITE);
    display.setTextSize(1);
    display.setCursor(10, 12); display.println("CLOUD OTA UPDATE");
    display.drawLine(0, 23, 128, 23, SSD1306_WHITE);
    display.setCursor(10, 32); display.println(snap.otaLine1);
    display.setCursor(10, 46); display.println(snap.otaLine2);
  } 
  else if (curBtnState == LOW && holdDuration >= 400 && !longPressHandled) {
    display.drawRect(0, 0, 128, 64, SSD1306_WHITE);
    display.setTextSize(1);
    if (holdDuration < 1500) {
      display.setCursor(16, 16); display.println("Tahan untuk Sync");
      display.setCursor(14, 28); display.println("atau Sleep (3.5s)");
    } else {
      display.setCursor(14, 16); display.println("Lepas: Sync Moodle");
      display.setCursor(14, 28); display.println("Tahan terus: SLEEP");
    }
    int barWidth = map(constrain(holdDuration, 400, 3500), 400, 3500, 4, 108);
    display.drawRect(10, 44, 108, 10, SSD1306_WHITE);
    display.fillRect(10, 44, barWidth, 10, SSD1306_WHITE);
  } 
  else if (snap.syncingNow) {
    display.drawRect(0, 0, 128, 64, SSD1306_WHITE);
    display.setTextSize(1);
    display.setCursor(14, 20); display.println("Sinkronisasi");
    display.setCursor(14, 34); display.println("Kalender EMAS3...");
  } 
  else if (snap.bannerText.length() > 0 && millis() < snap.bannerUntil) {
    display.drawRect(0, 0, 128, 64, SSD1306_WHITE);
    display.setTextSize(1);
    display.setCursor(12, 26); display.println(snap.bannerText);
  } 
  else {
    struct tm timeinfo;
    display.setTextSize(1);
    display.setCursor(0, 0);
    if (isApFallbackMode) display.print("AP: SmartDesk");
    else if (getLocalTime(&timeinfo)) display.printf("%02d:%02d:%02d WIB", timeinfo.tm_hour, timeinfo.tm_min, timeinfo.tm_sec);
    else display.print("Syncing NTP...");

    display.setCursor(92, 0);
    display.print(currentFwVersion);
    display.drawLine(0, 10, 128, 10, SSD1306_WHITE);

    if (snap.pomoState == "focus" || snap.pomoState == "break" || snap.pomoState == "paused" || isPomoAlarmActive) {
      display.setCursor(0, 16);
      if (snap.pomoState == "focus") display.print("POMODORO: FOCUS");
      else if (snap.pomoState == "break") display.print("POMODORO: BREAK");
      else display.print("POMODORO: PAUSED");

      display.setTextSize(2);
      display.setCursor(24, 30);
      display.printf("%02lu:%02lu", pomoDisplayRem / 60, pomoDisplayRem % 60);

      if (isPomoAlarmActive) {
        display.setTextSize(1);
        display.setCursor(22, 52); display.print("WAKTU HABIS!");
      }
    } else if (snap.nearestIdx != -1) {
      long diffSec = (long)snap.nearestTask.deadlineEpoch - (long)snap.nowEpoch;
      display.setCursor(1, 15);
      display.print(isCritical ? "! DEADLINE KRITIS !" : "TUGAS TERDEKAT:");
      display.setCursor(0, 27);
      String shortTitle = String(snap.nearestTask.title);
      if (shortTitle.length() > 21) shortTitle = shortTitle.substring(0, 20) + ".";
      display.print(shortTitle);

      long hrs = diffSec / 3600;
      long mins = (diffSec % 3600) / 60;
      display.setTextSize(2);
      display.setCursor(0, 44);
      if (hrs >= 24) display.printf("%ldh %ldj", hrs / 24, hrs % 24);
      else display.printf("%02ldj %02ldm", hrs, mins);
    } else {
      display.setCursor(0, 26); display.print("Tidak ada tugas");
      display.setCursor(0, 38); display.print("aktif di Moodle :)");
    }
    
    if (snap.muted) {
      display.setTextSize(1);
      display.setCursor(98, 55); display.print("MUTE");
    }
  }

  display.display();
}

void uiHardwareTask(void *pvParameters) {
  bool curBtnState = HIGH;
  unsigned long holdDuration = 0;
  bool longPressHandled = false;

  for (;;) {
    UiSnapshot snap = captureUiSnapshot();
    handlePhysicalButton(curBtnState, holdDuration, longPressHandled);

    // Hitung timer Pomodoro lokal
    uint32_t pomoDisplayRem = snap.pomoRemBase;
    bool triggerLocalAlarm = false;
    if (snap.pomoState == "focus" || snap.pomoState == "break") {
      if (snap.pomoEndEpoch > 1700000000) {
        pomoDisplayRem = (snap.pomoEndEpoch > snap.nowEpoch) ? (snap.pomoEndEpoch - snap.nowEpoch) : 0;
      } else {
        uint32_t elapsedSec = (millis() - snap.pomoSyncMs) / 1000;
        pomoDisplayRem = (snap.pomoRemBase > elapsedSec) ? (snap.pomoRemBase - elapsedSec) : 0;
      }

      if (pomoDisplayRem == 0) {
        triggerLocalAlarm = true;
        xSemaphoreTake(stateMutex, portMAX_DELAY);
        sys.pomoState = "idle";
        sys.pomoRemainingSec = 0;
        sys.localPomoFinished = true;
        sys.pushPomoDoneToFirebase = true;
        xSemaphoreGive(stateMutex);
      }
    }

    long diffSec = (snap.nearestIdx != -1) ? ((long)snap.nearestTask.deadlineEpoch - (long)snap.nowEpoch) : 999999;
    bool isCritical = (snap.nearestIdx != -1 && diffSec > 0 && diffSec < (long)snap.critThresholdSec);
    bool isPomoAlarmActive = snap.pomoAlert || snap.localDone || triggerLocalAlarm;

    updateLedAndBuzzer(snap, isCritical, isPomoAlarmActive);
    renderOledDisplay(snap, curBtnState, holdDuration, longPressHandled, pomoDisplayRem, isCritical, isPomoAlarmActive);

    vTaskDelay(pdMS_TO_TICKS(150));
  }
}