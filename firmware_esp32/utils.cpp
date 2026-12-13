#include "utils.h"
#include <time.h>

String cachedDoneList = "";
static bool doneListDirty = false;

uint32_t calcCRC32(const String &str) {
  uint32_t crc = 0xFFFFFFFF;
  for (size_t i = 0; i < str.length(); i++) {
    uint8_t c = str[i];
    crc ^= c;
    for (int j = 0; j < 8; j++) {
      crc = (crc >> 1) ^ (0xEDB88320 & -(crc & 1));
    }
  }
  return ~crc;
}

uint32_t parseIcsDateToEpoch(String dt) {
  dt.trim();
  int tIdx = dt.indexOf('T');
  if (tIdx < 8) return 0;

  struct tm t = {0};
  t.tm_year = dt.substring(0, 4).toInt() - 1900;
  t.tm_mon  = dt.substring(4, 6).toInt() - 1;
  t.tm_mday = dt.substring(6, 8).toInt();
  t.tm_hour = dt.substring(tIdx + 1, tIdx + 3).toInt();
  t.tm_min  = dt.substring(tIdx + 3, tIdx + 5).toInt();
  t.tm_sec  = dt.substring(tIdx + 5, tIdx + 7).toInt();

  time_t localEpoch = mktime(&t);
  if (dt.endsWith("Z")) {
    localEpoch += GMT_OFFSET_SEC;
  }
  return (uint32_t)localEpoch;
}

uint32_t getCurrentEpoch() {
  time_t now;
  time(&now);
  return (uint32_t)now;
}

bool isTaskDoneInNVS(const char* uidHex) {
  return cachedDoneList.indexOf(uidHex) != -1;
}

void markTaskDoneInNVS(const char* uidHex, bool done) {
  String target = String(uidHex) + ",";
  if (done && cachedDoneList.indexOf(target) == -1) {
    if (cachedDoneList.length() > 450) cachedDoneList = cachedDoneList.substring(90);
    cachedDoneList += target;
    doneListDirty = true;
  } else if (!done && cachedDoneList.indexOf(target) != -1) {
    cachedDoneList.replace(target, "");
    doneListDirty = true;
  }
}

void flushDoneListToNVS() {
  if (doneListDirty) {
    prefs.putString("done_uids", cachedDoneList);
    doneListDirty = false;
  }
}