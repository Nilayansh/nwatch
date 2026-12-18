#pragma once

#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif

typedef struct BlePhoneTime {
  uint16_t year;
  uint8_t month;
  uint8_t day;
  uint8_t hour;
  uint8_t minute;
  uint8_t second;
} BlePhoneTime;

typedef struct BlePhoneNotification {
  uint8_t category;
  uint8_t flags;
  char app[49];
  char title[73];
  char message[181];
} BlePhoneNotification;

typedef struct BleCompanionCmd {
  uint8_t cmd;
  uint8_t arg0;
  uint8_t arg1;
  uint8_t arg2;
} BleCompanionCmd;

typedef struct BleWatchStatus {
  uint16_t year;
  uint8_t month;
  uint8_t day;
  uint8_t hour;
  uint8_t minute;
  uint8_t second;
  uint8_t watchface;
  uint8_t invert;
  uint8_t brightness;
  uint8_t sleepSetting;
  uint8_t alarmOn;
  uint8_t alarmH;
  uint8_t alarmM;
  uint8_t rtcOk;
  int16_t tempC_x100;
  uint8_t eventSeq;
  uint8_t eventCode;
} BleWatchStatus;

enum {
  BLE_EVT_NONE            = 0,
  BLE_EVT_FIND_PHONE      = 1,
  BLE_EVT_ACK_NOTICE      = 2,
  BLE_EVT_MEDIA_PLAY      = 3,
  BLE_EVT_MEDIA_NEXT      = 4,
  BLE_EVT_MEDIA_PREV      = 5,
  BLE_EVT_MEDIA_VOL_UP    = 6,
  BLE_EVT_MEDIA_VOL_DOWN  = 7,
  BLE_EVT_MEDIA_MUTE      = 8,
  BLE_EVT_LOCK_DEVICE     = 9
};

enum {
  BLE_CMD_SYNC_TIME      = 0x01,
  BLE_CMD_NOTIFY         = 0x02,
  BLE_CMD_SET_FACE       = 0x03,
  BLE_CMD_SET_DISPLAY    = 0x04,
  BLE_CMD_SET_ALARM      = 0x05,
  BLE_CMD_REQ_STATUS     = 0x06,
  BLE_CMD_WAKE_SCREEN    = 0x07,
  BLE_CMD_SET_NOTE       = 0x08,
  BLE_CMD_SET_MEDIA_INFO = 0x09,
  BLE_CMD_SET_PHONE_ENV  = 0x0A,
  BLE_CMD_SET_ART        = 0x0B
};

enum {
  BLE_MEDIA_PLAY_PAUSE = 0,
  BLE_MEDIA_NEXT       = 1,
  BLE_MEDIA_PREV       = 2,
  BLE_MEDIA_VOL_UP     = 3,
  BLE_MEDIA_VOL_DOWN   = 4,
  BLE_MEDIA_MUTE       = 5
};

bool blePhoneInit(bool resetBonds);
bool blePhoneShutdown();
bool blePhoneResetPairing();
bool blePhonePaused();
void blePhonePoll();
bool blePhoneTakeTime(BlePhoneTime *value);
bool blePhoneTakeNotification(BlePhoneNotification *value);
bool blePhoneTakeCommand(BleCompanionCmd *value);
bool blePhoneTakeNote(char *out, size_t capacity);
bool blePhoneTakeMediaInfo(char *title, size_t titleCap, char *artist, size_t artistCap);
bool blePhoneTakePhoneEnv(uint8_t *phoneBatt, int8_t *weatherTempC, uint8_t *weatherCond);
bool blePhoneTakeArtChunk(uint8_t *chunkIdx, uint8_t *data128);
void blePhonePublishStatus(const BleWatchStatus *status, bool notifyNow);
bool blePhoneSendMedia(uint8_t mediaAction);
bool blePhoneSendMacLock();
bool blePhoneConnected();
bool blePhoneSecured();
bool blePhoneReady();
bool bleCompanionActive();
const char *blePhoneStateText();
#ifdef __cplusplus
}
#endif

