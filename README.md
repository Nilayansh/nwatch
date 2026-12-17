# NWatch C3 — Custom ESP32-C3 Smartwatch & Android Companion

Custom ESP32-C3 smartwatch firmware + Wokwi simulator sketch + Mac USB OLED viewer + Flutter Android companion app.

## Structure
- `nwatch-source/` — Customized ESP32-C3 PlatformIO firmware (NimBLE Companion GATT + BLE HID Media/Mac Lock + Auto Light Sleep + Snake, Dino Run, Pomodoro, Calculator, Stopwatch, Notes, Notices, Find My Phone, 64×32 Pixel Art).
- `nwatch_app/` — Flutter Android companion app (Notification forwarding with per-app allowlist, Now Playing sync, AudioManager media/volume control, GPS/City Live Weather, 64×32 Badge Studio, Watchface switcher, Auto-reconnect).
- `sketch.ino` & `diagram.json` — Wokwi simulator version.
- `mac_oled_viewer.py` — Live USB Serial 128×64 OLED mirror & keyboard controller for macOS.

## Credits & License
- Watch firmware in `nwatch-source/` is based on **NWatch** by Zak Kemble and **nwatch-esp32c3** by Huy Vector, licensed under **GPLv3** (see `nwatch-source/License.txt`).
