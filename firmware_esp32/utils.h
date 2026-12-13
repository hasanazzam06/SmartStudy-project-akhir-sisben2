#ifndef UTILS_H
#define UTILS_H

#include "config.h"

extern String cachedDoneList;

uint32_t calcCRC32(const String &str);
uint32_t parseIcsDateToEpoch(String dt);
uint32_t getCurrentEpoch();

bool isTaskDoneInNVS(const char* uidHex);
void markTaskDoneInNVS(const char* uidHex, bool done);
void flushDoneListToNVS();

#endif