#include <WiFi.h>
#include <Wire.h>
#include <time.h>
#include <esp_task_wdt.h>
#include <driver/gpio.h>

#include "config.h"
#include "utils.h"
#include "network_manager.h"
#include "ui_hardware.h"

// Definisi Variabel Global (sesuai deklarasi extern di config.h)
TaskItem taskList[MAX_TASKS];
int taskCount = 0;
SystemState sys;
String currentFwVersion = FW_VERSION;

SemaphoreHandle_t stateMutex;
Preferences prefs;
Adafruit_SSD1306 display(SCREEN_WIDTH, SCREEN_HEIGHT, &Wire, -1);
CRGB leds[NUM_LEDS];
bool isApFallbackMode = false;

void setup() {
  Serial.begin(115200);
  gpio_hold_dis((gpio_num_t)PIN_LED_WS2812);

  pinMode(PIN_BUTTON, INPUT_PULLUP);
  pinMode(PIN_BUZZER, OUTPUT);
  digitalWrite(PIN_BUZZER, LOW);

  Wire.begin(PIN_OLED_SDA, PIN_OLED_SCL);
  Wire.setClock(400000);
  display.begin(SSD1306_SWITCHCAPVCC, OLED_ADDR);

  prefs.begin("smartdesk", false);
  sys.criticalSec = prefs.getUInt("crit_min", 180) * 60UL;
  currentFwVersion = prefs.getString("fw_ver", FW_VERSION);
  cachedDoneList = prefs.getString("done_uids", "");
  String savedSsid = prefs.getString("wifi_ssid", DEFAULT_WIFI_SSID);
  String savedPass = prefs.getString("wifi_pass", DEFAULT_WIFI_PASS);
  sys.icsUrl = prefs.getString("ics_url", sys.icsUrl);

  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(SSD1306_WHITE);
  display.setCursor(10, 18); display.println("Smart Study Desk");
  display.setCursor(10, 31); display.println("FW: " + currentFwVersion);
  display.setCursor(10, 44); display.println("Menghubungkan...");
  display.display();

  FastLED.addLeds<WS2812B, PIN_LED_WS2812, GRB>(leds, NUM_LEDS);
  fill_solid(leds, NUM_LEDS, CRGB::Blue);
  FastLED.setBrightness(50);
  FastLED.show();

  WiFi.mode(WIFI_STA);
  WiFi.begin(savedSsid.c_str(), savedPass.c_str());

  unsigned long startAttempt = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - startAttempt < 15000) {
    delay(500);
    Serial.print(".");
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("\n[WIFI] Terhubung! IP: " + WiFi.localIP().toString());
    configTime(GMT_OFFSET_SEC, DAYLIGHT_OFFSET, NTP_SERVER);
  } else {
    Serial.println("\n[WIFI] Gagal! Masuk ke mode AP: SmartDesk-Setup");
    startApFallback();
  }

  esp_task_wdt_config_t wdt_config = {
    .timeout_ms = WDT_TIMEOUT_SEC * 1000,
    .idle_core_mask = 0,
    .trigger_panic = true
  };
  esp_task_wdt_init(&wdt_config);

  stateMutex = xSemaphoreCreateMutex();

  if (esp_sleep_get_wakeup_cause() == ESP_SLEEP_WAKEUP_EXT0) {
    sys.manualWakeOverride = true;
    while (digitalRead(PIN_BUTTON) == LOW) delay(20);
  }

  xTaskCreatePinnedToCore(networkTask, "NetworkTask", 12288, NULL, 1, NULL, 0);
  xTaskCreatePinnedToCore(uiHardwareTask, "UITask", 6144, NULL, 2, NULL, 1);
}

void loop() {
  vTaskDelay(portMAX_DELAY);
}