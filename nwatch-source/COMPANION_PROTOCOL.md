# NWatch Companion BLE Protocol (Android / Flutter)

## GATT Service & Characteristics
- **Device Name**: `NWatch C3`
- **Service UUID**: `a1b20001-6f3c-4e8a-9d12-8b7c6e5f4a01`
- **RX Characteristic (Phone → Watch, `WRITE` / `WRITE_NO_RSP`)**:
  `a1b20002-6f3c-4e8a-9d12-8b7c6e5f4a01`
- **TX Characteristic (Watch → Phone, `READ` / `NOTIFY`)**:
  `a1b20003-6f3c-4e8a-9d12-8b7c6e5f4a01`

---

## RX Commands (Phone → Watch)

| Cmd | Name | Payload |
|-----|------|---------|
| `0x01` | `SYNC_TIME` | `[year_lo, year_hi, month (1..12), day (1..31), hour (0..23), minute (0..59), second (0..59)]` (8 bytes total) |
| `0x02` | `NOTIFY` | `[category, flags, appLen, titleLen, msgLen, ...appBytes, ...titleBytes, ...msgBytes]` (`app` max 48B, `title` max 72B, `msg` max 180B) |
| `0x03` | `SET_FACE` | `[watchface (0..10)]` |
| `0x04` | `SET_DISPLAY` | `[invert (0/1), brightness (0..3), sleepSetting (0..5)]` |
| `0x05` | `SET_ALARM` | `[alarmOn (0/1), hour (0..23), minute (0..59)]` |
| `0x06` | `REQ_STATUS` | `[]` (triggers immediate TX Notify) |
| `0x07` | `WAKE_SCREEN` | `[]` (wakes OLED & resets sleep timer) |
| `0x08` | `SET_NOTE` | `[noteLen (0..180), ...noteBytes]` (persists note to NVS & displays in Notes app) |
| `0x09` | `SET_MEDIA_INFO` | `[titleLen (0..48), artistLen (0..48), ...titleBytes, ...artistBytes]` (Now Playing on MP3 tab) |
| `0x0A` | `SET_PHONE_ENV` | `[phoneBatt (0..100, 255=N/A), weatherTempC (int8, -128=N/A), weatherCond (0..5)]` |
| `0x0B` | `SET_ART` | `[chunkIdx (0 or 1), ...128 bytes]` (64×32 1-bit pixel art, 256 bytes total) |

---

## BLE HID Service (`0x1812`) — Phone & Mac Media/Lock
- **Report ID 1 (Consumer Control)**: Play/Pause (`0x00CD`), Next (`0x00B5`), Prev (`0x00B6`), Vol+ (`0x00E9`), Vol- (`0x00EA`), Mute (`0x00E2`).
- **Report ID 2 (Keyboard)**: Mac Lock (`Ctrl + Cmd + Q`).

---

## TX Status Packet (Watch → Phone, 19 bytes)

| Byte(s) | Field | Notes |
|---------|-------|-------|
| `0..1` | `year` | `uint16` little-endian |
| `2` | `month` | `1..12` |
| `3` | `day` | `1..31` |
| `4` | `hour` | `0..23` |
| `5` | `minute` | `0..59` |
| `6` | `second` | `0..59` |
| `7` | `watchface` | `0..10` |
| `8` | `invert` | `0` or `1` |
| `9` | `brightness` | `0..3` |
| `10` | `sleepSetting` | `0..5` (`5S, 10S, 20S, 5M, 10M, ALWAYS ON`) |
| `11` | `alarmOn` | `0` or `1` |
| `12` | `alarmH` | `0..23` |
| `13` | `alarmM` | `0..59` |
| `14` | `rtcOk` | `1` if DS3231 present & valid, else `0` |
| `15..16` | `tempC_x100` | `int16` little-endian (e.g. `2525` = `25.25°C`, `-32768` if unavailable) |
| `17` | `eventSeq` | Increments whenever watch emits an event |
| `18` | `eventCode` | `0=NONE`, `1=FIND_PHONE`, `2=ACK_NOTICE` |
