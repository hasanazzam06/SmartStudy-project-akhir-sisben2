#include "moodle_sync.h"
#include "utils.h"
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <ArduinoJson.h>
#include <esp_task_wdt.h>

static void sortTasksByDeadline(TaskItem* arr, int count) {
  for (int i = 0; i < count - 1; i++) {
    for (int j = 0; j < count - i - 1; j++) {
      if (arr[j].deadlineEpoch > arr[j + 1].deadlineEpoch) {
        TaskItem swapTmp = arr[j];
        arr[j] = arr[j + 1];
        arr[j + 1] = swapTmp;
      }
    }
  }
}

bool fetchAndParseMoodleICS(String &outErrorMsg, String &outTasksJson) {
  xSemaphoreTake(stateMutex, portMAX_DELAY);
  String url = sys.icsUrl;
  xSemaphoreGive(stateMutex);

  if (url.length() < 15 || !url.startsWith("http")) {
    outErrorMsg = "URL Invalid";
    return false;
  }

  Serial.println("[MOODLE] Mengunduh kalender EMAS3 UI...");
  WiFiClientSecure icsClient;
  icsClient.setInsecure();

  HTTPClient http;
  http.setConnectTimeout(10000);
  http.setTimeout(10000);
  http.setFollowRedirects(HTTPC_STRICT_FOLLOW_REDIRECTS);

  if (!http.begin(icsClient, url)) {
    outErrorMsg = "No Koneksi";
    return false;
  }

  esp_task_wdt_reset();
  int httpCode = http.GET();
  esp_task_wdt_reset();

  if (httpCode != HTTP_CODE_OK) {
    outErrorMsg = "HTTP Err: " + String(httpCode);
    http.end();
    return false;
  }

  String payload = http.getString();
  http.end();
  esp_task_wdt_reset();

  if (payload.indexOf("BEGIN:VCALENDAR") == -1) {
    outErrorMsg = "Bukan ICS";
    return false;
  }

  TaskItem tempTasks[MAX_TASKS];
  int tempCount = 0;
  uint32_t nowEpoch = getCurrentEpoch();

  bool inEvent = false;
  String curUid = "", curSummary = "", curCategory = "";
  time_t curDueEpoch = 0;

  int startIdx = 0;
  while (startIdx < payload.length()) {
    int endIdx = payload.indexOf('\n', startIdx);
    if (endIdx == -1) endIdx = payload.length();

    String line = payload.substring(startIdx, endIdx);
    line.trim();
    startIdx = endIdx + 1;

    if (line == "BEGIN:VEVENT") {
      inEvent = true;
      curUid = ""; curSummary = ""; curCategory = ""; curDueEpoch = 0;
    } 
    else if (line == "END:VEVENT" && inEvent) {
      inEvent = false;
      if (curSummary.endsWith(" opens")) continue;
      if (nowEpoch > 86400UL && curDueEpoch <= (nowEpoch - 86400UL)) continue;

      curSummary.replace(" is due", "");
      curSummary.replace(" closes", " (Tutup)");
      curSummary.replace("\\;", ";");
      curSummary.replace("\\,", ",");
      curSummary.replace("&amp;", "&");

      int dashIdx = curCategory.indexOf(" - ");
      if (dashIdx > 0) curCategory = curCategory.substring(0, dashIdx);

      if (curUid.length() > 0 && curSummary.length() > 0 && tempCount < MAX_TASKS) {
        uint32_t crc = calcCRC32(curUid);
        snprintf(tempTasks[tempCount].uid, sizeof(tempTasks[tempCount].uid), "%08x", crc);
        curSummary.toCharArray(tempTasks[tempCount].title, sizeof(tempTasks[tempCount].title));
        
        String courseStr = curCategory.length() > 0 ? curCategory : "EMAS3 UI";
        courseStr.toCharArray(tempTasks[tempCount].course, sizeof(tempTasks[tempCount].course));

        tempTasks[tempCount].deadlineEpoch = curDueEpoch;
        tempTasks[tempCount].isDone = isTaskDoneInNVS(tempTasks[tempCount].uid);
        tempCount++;
      }
    } 
    else if (inEvent) {
      if (line.startsWith("UID:")) curUid = line.substring(4);
      else if (line.startsWith("SUMMARY:")) curSummary = line.substring(8);
      else if (line.startsWith("DTSTART:")) curDueEpoch = parseIcsDateToEpoch(line.substring(8));
      else if (line.startsWith("CATEGORIES:")) curCategory = line.substring(11);
    }
  }

  sortTasksByDeadline(tempTasks, tempCount);

  xSemaphoreTake(stateMutex, portMAX_DELAY);
  taskCount = tempCount;
  for (int i = 0; i < taskCount; i++) taskList[i] = tempTasks[i];
  xSemaphoreGive(stateMutex);

  JsonDocument tasksDoc;
  JsonObject root = tasksDoc.to<JsonObject>();
  for (int i = 0; i < taskCount; i++) {
    JsonObject item = root[tempTasks[i].uid].to<JsonObject>();
    item["title"] = tempTasks[i].title;
    item["course"] = tempTasks[i].course;
    item["due_epoch"] = tempTasks[i].deadlineEpoch;
    item["is_done"] = tempTasks[i].isDone;
  }

  serializeJson(tasksDoc, outTasksJson);
  return true;
}