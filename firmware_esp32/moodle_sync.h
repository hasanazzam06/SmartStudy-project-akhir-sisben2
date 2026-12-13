#ifndef MOODLE_SYNC_H
#define MOODLE_SYNC_H

#include "config.h"

// Mengunduh & mem-parsing .ics ke taskList, lalu mengembalikan string JSON siap kirim ke Firebase
bool fetchAndParseMoodleICS(String &outErrorMsg, String &outTasksJson);

#endif