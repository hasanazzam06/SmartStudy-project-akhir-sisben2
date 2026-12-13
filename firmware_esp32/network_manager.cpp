#define ENABLE_USER_AUTH
#define ENABLE_DATABASE

#include "network_manager.h"
#include "moodle_sync.h"
#include "utils.h"
#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPUpdate.h>
#include <WebServer.h>
#include <ArduinoJson.h>
#include <FirebaseClient.h>
#include <esp_task_wdt.h>
#include <driver/gpio.h>
#include <driver/rtc_io.h>

static WebServer fallbackServer(80);
static WiFiClientSecure sslClient;
static AsyncClientClass aClient(sslClient);
static FirebaseApp app;
static RealtimeDatabase Database;

// --- 1. AP FALLBACK ---
void startApFallback() {
  isApFallbackMode = true;
  WiFi.mode(WIFI_AP);
  WiFi.softAP("SmartDesk-Setup", "12345678");

  fallbackServer.on("/", []() {
    String html = "<h2>Smart Study Desk - Setup Wi-Fi</h2>"
                  "<form action='/save' method='POST'>"
                  "SSID Wi-Fi:<br><input name='ssid'><br>"
                  "Password:<br><input name='pass' type='password'><br>"
                  "URL Moodle (.ics):<br><input name='ics'><br><br>"
                  "<input type='submit' value='Simpan & Restart'></form>";
    fallbackServer.send(200, "text/html", html);
  });

  fallbackServer.on("/save", HTTP_POST, []() {
    if (fallbackServer.hasArg("ssid") && fallbackServer.arg("ssid").length() > 0) {
      prefs.putString("wifi_ssid", fallbackServer.arg("ssid"));
      prefs.putString("wifi_pass", fallbackServer.arg("pass"));
    }
    if (fallbackServer.hasArg("ics") && fallbackServer.arg("ics").length() > 0) {
      prefs.putString("ics_url", fallbackServer.arg("ics"));
    }
    fallbackServer.send(200, "text/html", "Tersimpan! ESP32 sedang restart...");
    delay(1000);
    ESP.restart();
  });

  fallbackServer.begin();
}

// --- 2. CLOUD OTA ---
static void performCloudOta(const String &binUrl, const String &targetVer) {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  sys.isOtaRunning = true;
  sys.otaOverlayLine1 = "Mengunduh " + targetVer;
  sys.otaOverlayLine2 = "Jangan matikan!";
  xSemaphoreGive(stateMutex);

  vTaskDelay(pdMS_TO_TICKS(300));
  fill_solid(leds, NUM_LEDS, CRGB::Blue);
  FastLED.setBrightness(30);
  FastLED.show();

  Database.set<bool>(aClient, String(DEVICE_PATH) + "/ota/trigger", false);
  if (!binUrl.startsWith("http")) {
    Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/status", "failed");
    Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/error_msg", "URL tidak valid");
    xSemaphoreTake(stateMutex, portMAX_DELAY);
    sys.isOtaRunning = false;
    sys.syncStatusBanner = "OTA Gagal: URL Salah";
    sys.syncBannerUntilMs = millis() + 4000;
    xSemaphoreGive(stateMutex);
    return;
  }

  Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/status", "downloading");
  Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/error_msg", "");

  esp_task_wdt_delete(NULL);
  httpUpdate.rebootOnUpdate(false);
  httpUpdate.setFollowRedirects(HTTPC_STRICT_FOLLOW_REDIRECTS);

  WiFiClientSecure otaClient;
  otaClient.setInsecure();
  otaClient.setTimeout(15000);

  t_httpUpdate_return ret = httpUpdate.update(otaClient, binUrl);

  if (ret == HTTP_UPDATE_OK) {
    if (targetVer.length() > 0) prefs.putString("fw_ver", targetVer);
    Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/status", "success");
    
    xSemaphoreTake(stateMutex, portMAX_DELAY);
    sys.otaOverlayLine1 = "OTA Berhasil!";
    sys.otaOverlayLine2 = "Restarting...";
    xSemaphoreGive(stateMutex);
    
    vTaskDelay(pdMS_TO_TICKS(1500));
    ESP.restart();
  } else {
    String errDetail = httpUpdate.getLastErrorString();
    Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/status", "failed");
    Database.set<String>(aClient, String(DEVICE_PATH) + "/ota/error_msg", errDetail);

    xSemaphoreTake(stateMutex, portMAX_DELAY);
    sys.isOtaRunning = false;
    sys.syncStatusBanner = "OTA Gagal (" + String(httpUpdate.getLastError()) + ")";
    sys.syncBannerUntilMs = millis() + 4000;
    xSemaphoreGive(stateMutex);

    esp_task_wdt_add(NULL);
  }
}

// --- 3. DEEP SLEEP ---
static void enterDeepSleep(bool useTimerWakeup, uint64_t sleepSeconds = 0) {
  Serial.println("[POWER] Memasuki mode Deep Sleep...");
  Database.set<bool>(aClient, String(DEVICE_PATH) + "/control/sleep_now", false);
  Database.set<String>(aClient, String(DEVICE_PATH) + "/status/state", "DEEP_SLEEP");
  delay(400);

  display.ssd1306_command(SSD1306_DISPLAYOFF);
  fill_solid(leds, NUM_LEDS, CRGB::Black);
  FastLED.show();
  delay(10);
  pinMode(PIN_LED_WS2812, OUTPUT);
  digitalWrite(PIN_LED_WS2812, LOW);
  gpio_hold_en((gpio_num_t)PIN_LED_WS2812);

  rtc_gpio_pullup_en((gpio_num_t)PIN_BUTTON);
  rtc_gpio_pulldown_dis((gpio_num_t)PIN_BUTTON);
  esp_sleep_enable_ext0_wakeup((gpio_num_t)PIN_BUTTON, 0);

  if (useTimerWakeup && sleepSeconds > 0) {
    esp_sleep_enable_timer_wakeup(sleepSeconds * 1000000ULL);
  }
  esp_deep_sleep_start();
}

static void checkScheduledDeepSleep() {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  bool manualSleep = sys.sleepNowTrigger;
  bool wakeOverride = sys.manualWakeOverride;
  xSemaphoreGive(stateMutex);

  if (manualSleep) {
    enterDeepSleep(false, 0);
    return;
  }

  struct tm timeinfo;
  if (!getLocalTime(&timeinfo)) return;

  if (timeinfo.tm_hour >= 5 && wakeOverride) {
    xSemaphoreTake(stateMutex, portMAX_DELAY);
    sys.manualWakeOverride = false;
    xSemaphoreGive(stateMutex);
    wakeOverride = false;
  }

  if (timeinfo.tm_hour >= 1 && timeinfo.tm_hour < 5 && !wakeOverride) {
    int secsToFive = ((4 - timeinfo.tm_hour) * 3600) + ((59 - timeinfo.tm_min) * 60) + (60 - timeinfo.tm_sec);
    enterDeepSleep(true, (uint64_t)secsToFive);
  }
}

// --- 4. SUB-FUNGSI NETWORK LOOP ---
static void pollFirebaseConfig() {
  String rawJson = Database.get<String>(aClient, DEVICE_PATH);
  if (aClient.lastError().code() != 0 || rawJson.length() <= 10) return;

  JsonDocument doc;
  if (deserializeJson(doc, rawJson) != DeserializationError::Ok) return;

  xSemaphoreTake(stateMutex, portMAX_DELAY);

  uint32_t remoteCritMin = doc["config"]["critical_minutes"] | 180;
  if (remoteCritMin > 0 && (remoteCritMin * 60UL) != sys.criticalSec) {
    sys.criticalSec = remoteCritMin * 60UL;
    prefs.putUInt("crit_min", remoteCritMin);
  }

  sys.ledAutoMode = doc["led"]["auto_mode"] | true;
  sys.ledR = doc["led"]["r"] | 245;
  sys.ledG = doc["led"]["g"] | 158;
  sys.ledB = doc["led"]["b"] | 11;
  sys.ledBrightness = doc["led"]["brightness"] | 204;

  if (!sys.pushMuteToFirebase) {
    sys.muteBuzzer = doc["control"]["mute_buzzer"] | false;
  }
  if (doc["control"]["sleep_now"] == true) {
    sys.sleepNowTrigger = true;
  }

  if (!sys.pushPomoDoneToFirebase) {
    String newPomoState = doc["pomodoro"]["state"] | "idle";
    uint32_t newRemSec = doc["pomodoro"]["remaining_sec"] | 1500;
    uint32_t newEndEpoch = doc["pomodoro"]["end_epoch"] | 0;
    if (newPomoState != sys.pomoState || newRemSec != sys.pomoRemainingSec || newEndEpoch != sys.pomoEndEpoch) {
      sys.pomoState = newPomoState;
      sys.pomoRemainingSec = newRemSec;
      sys.pomoEndEpoch = newEndEpoch;
      sys.pomoSyncMillis = millis();
    }
    sys.pomoSoundAlert = doc["pomodoro"]["sound_alert"] | false;
  }

  String remoteIcs = doc["config"]["ics_url"] | "";
  if (remoteIcs.length() > 10 && remoteIcs != sys.icsUrl) {
    sys.icsUrl = remoteIcs;
    prefs.putString("ics_url", sys.icsUrl);
    sys.syncNowTrigger = true;
  }
  if (doc["config"]["sync_now"] == true) sys.syncNowTrigger = true;

  JsonObject tasksObj = doc["tasks"].as<JsonObject>();
  for (int i = 0; i < taskCount; i++) {
    if (!tasksObj[taskList[i].uid].isNull()) {
      bool remoteDone = tasksObj[taskList[i].uid]["is_done"] | false;
      if (remoteDone != taskList[i].isDone) {
        taskList[i].isDone = remoteDone;
        markTaskDoneInNVS(taskList[i].uid, remoteDone);
      }
    }
  }

  sys.wifiScanTrigger = doc["wifi_mgr"]["scan_trigger"] | false;
  sys.wifiConnectTrigger = doc["wifi_mgr"]["connect_trigger"] | false;
  sys.newSsid = doc["wifi_mgr"]["new_ssid"] | "";
  sys.newPass = doc["wifi_mgr"]["new_pass"] | "";

  sys.otaTrigger = doc["ota"]["trigger"] | false;
  sys.otaBinUrl = doc["ota"]["bin_url"] | "";
  sys.otaTargetVer = doc["ota"]["target_version"] | "";

  xSemaphoreGive(stateMutex);
  flushDoneListToNVS();
}

static void handleOutboundSync() {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  bool pushPomo = sys.pushPomoDoneToFirebase;
  bool alertState = sys.localPomoFinished;
  if (pushPomo) sys.pushPomoDoneToFirebase = false;

  bool pushMute = sys.pushMuteToFirebase;
  bool targetMute = sys.muteBuzzer;
  if (pushMute) sys.pushMuteToFirebase = false;
  xSemaphoreGive(stateMutex);

  if (pushPomo) {
    JsonDocument pomoDoc;
    pomoDoc["state"] = "idle";
    pomoDoc["remaining_sec"] = 0;
    pomoDoc["end_epoch"] = 0;
    pomoDoc["sound_alert"] = alertState;
    String pomoJson;
    serializeJson(pomoDoc, pomoJson);
    Database.update<object_t>(aClient, String(DEVICE_PATH) + "/pomodoro", object_t(pomoJson));
  }

  if (pushMute) {
    Database.set<bool>(aClient, String(DEVICE_PATH) + "/control/mute_buzzer", targetMute);
  }
}

static void handleMoodleSync(unsigned long &lastIcsSyncMs) {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  bool triggerSync = sys.syncNowTrigger;
  xSemaphoreGive(stateMutex);

  if (getCurrentEpoch() <= 1700000000) return;
  if (!triggerSync && lastIcsSyncMs != 0 && (millis() - lastIcsSyncMs <= 1800000UL)) return;

  xSemaphoreTake(stateMutex, portMAX_DELAY);
  sys.syncNowTrigger = false;
  sys.isSyncingIcs = true;
  xSemaphoreGive(stateMutex);

  lastIcsSyncMs = millis();
  Database.set<bool>(aClient, String(DEVICE_PATH) + "/config/sync_now", false);
  Database.set<String>(aClient, String(DEVICE_PATH) + "/config/sync_status", "syncing");

  String syncErr = "", tasksJson = "";
  bool syncOk = fetchAndParseMoodleICS(syncErr, tasksJson);

  if (syncOk) {
    Database.set<object_t>(aClient, String(DEVICE_PATH) + "/tasks", object_t(tasksJson));
    Database.set<int>(aClient, String(DEVICE_PATH) + "/status/last_sync_epoch", getCurrentEpoch());
  }

  xSemaphoreTake(stateMutex, portMAX_DELAY);
  sys.isSyncingIcs = false;
  sys.syncStatusBanner = syncOk ? ("Sync OK: " + String(taskCount) + " Tugas") : ("Gagal: " + syncErr);
  sys.syncBannerUntilMs = millis() + 3500;
  xSemaphoreGive(stateMutex);

  Database.set<String>(aClient, String(DEVICE_PATH) + "/config/sync_status", syncOk ? "ok" : "failed");
  Database.set<String>(aClient, String(DEVICE_PATH) + "/config/sync_error", syncErr);
}

static void handleWifiAndOta() {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  bool doScan = sys.wifiScanTrigger;
  bool doConnect = sys.wifiConnectTrigger;
  String ssid = sys.newSsid;
  String pass = sys.newPass;
  bool doOta = sys.otaTrigger;
  String otaUrl = sys.otaBinUrl;
  String otaVer = sys.otaTargetVer;
  xSemaphoreGive(stateMutex);

  if (doScan) {
    Database.set<bool>(aClient, String(DEVICE_PATH) + "/wifi_mgr/scan_trigger", false);
    int n = WiFi.scanNetworks();
    JsonDocument scanDoc;
    JsonArray arr = scanDoc.to<JsonArray>();
    for (int i = 0; i < min(n, 8); i++) {
      JsonObject net = arr.add<JsonObject>();
      net["ssid"] = WiFi.SSID(i);
      net["rssi"] = WiFi.RSSI(i);
      net["sec"] = (WiFi.encryptionType(i) != WIFI_AUTH_OPEN);
    }
    String scanJson;
    serializeJson(scanDoc, scanJson);
    Database.set<object_t>(aClient, String(DEVICE_PATH) + "/wifi_mgr/scan_results", object_t(scanJson));
  }

  if (doConnect && ssid.length() > 0) {
    prefs.putString("wifi_ssid", ssid);
    prefs.putString("wifi_pass", pass);
    Database.set<bool>(aClient, String(DEVICE_PATH) + "/wifi_mgr/connect_trigger", false);
    Database.set<String>(aClient, String(DEVICE_PATH) + "/wifi_mgr/new_pass", "");
    delay(500);
    ESP.restart();
  }

  if (doOta && otaUrl.startsWith("http")) {
    performCloudOta(otaUrl, otaVer);
  }
}

// --- 5. TASK UTAMA CORE 0 ---
void networkTask(void *pvParameters) {
  esp_task_wdt_add(NULL);

  sslClient.setInsecure();
  NoAuth noAuth;
  initializeApp(aClient, app, getAuth(noAuth));
  app.getApp<RealtimeDatabase>(Database);
  Database.url(DATABASE_URL);

  unsigned long lastPollMs = 0;
  unsigned long lastIcsSyncMs = 0;
  unsigned long lastHeartbeatMs = 0;
  bool initialSyncDone = false;

  for (;;) {
    esp_task_wdt_reset();

    if (isApFallbackMode) {
      fallbackServer.handleClient();
      vTaskDelay(pdMS_TO_TICKS(10));
      continue;
    }

    app.loop();
    if (app.ready()) {
      if (!initialSyncDone) {
        JsonDocument statusDoc;
        statusDoc["state"] = "ONLINE";
        statusDoc["fw_version"] = currentFwVersion;
        statusDoc["wifi/ssid"] = WiFi.SSID();
        statusDoc["wifi/rssi"] = WiFi.RSSI();
        statusDoc["last_seen_epoch"] = getCurrentEpoch();
        String statusJson;
        serializeJson(statusDoc, statusJson);
        Database.update<object_t>(aClient, String(DEVICE_PATH) + "/status", object_t(statusJson));
        initialSyncDone = true;
      }

      if (millis() - lastPollMs >= 1500) {
        lastPollMs = millis();
        pollFirebaseConfig();
      }

      handleOutboundSync();

      if (millis() - lastHeartbeatMs >= 10000) {
        lastHeartbeatMs = millis();
        Database.set<int>(aClient, String(DEVICE_PATH) + "/status/last_seen_epoch", getCurrentEpoch());
      }

      handleMoodleSync(lastIcsSyncMs);
      handleWifiAndOta();
      checkScheduledDeepSleep();
    }

    vTaskDelay(pdMS_TO_TICKS(50));
  }
}