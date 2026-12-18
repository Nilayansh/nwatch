# NWatch C3 — Cozy Cyberdeck Smartwatch & Android Companion

> Custom ESP32-C3 smartwatch OS, Flutter Android companion app, and live cross-platform USB OLED simulator — built as a single unified monorepo so firmware and app stay in sync.

---

## Highlights

### Watch Firmware (`nwatch-source/`)
- **11 Watchfaces** (`NORMAL`, `SCAN`, `ANALOG`, `PIXEL`, `MINIMAL`, `DATA`, `RAIN`, `MATRIX`, `CLOCK`, `BIGTIME`, `CUBE`) with animated transitions and curved selector wheel.
- **BLE Companion GATT + HID Remote:**
  - **Media & Volume Controls** (`MP3` / `VOL` tabs with Now-Playing title & artist display).
  - **Universal Lock Device** (`LCK` tab — locks your connected Android phone via the companion app or locks a paired Mac via BLE HID).
  - **Notifications & Quick Notes** with 5-message history and acknowledgement feedback.
  - **Find My Phone** (rings your phone alarm even on silent).
  - **64×32 Pixel Art Badge** pushed wirelessly from the phone.
- **Built-in Watch Apps & Games:** Stopwatch, Calculator, Pomodoro timer, Alarms, Snake, Dino Run, Diagnostics, and Display/Sleep settings.
- **Power-Aware Architecture:** 80MHz/10MHz dynamic frequency scaling + automatic ESP32-C3 light sleep on battery (automatically paused while USB Serial OLED mirroring is active).

### Android Companion App (`nwatch_app/`)
- **Cozy Cyberdeck UI** with custom hand-drawn mascot, animated splash, and zero-hang startup.
- **Auto-Reconnect BLE Service** with resilient disconnect handling.
- **Smart Notification Bridge** with per-app allowlist, 5-second duplicate filtering, and Now-Playing metadata sync.
- **Live Weather & Battery Sync** (GPS or city lookup via Open-Meteo).
- **64×32 Badge Studio** with brush sizes, eraser, presets (`SMILEY`, `HEART`, `SKULL`), and 40-step Undo/Redo.
- **Animated Watchface Previews** mirroring the actual watchfaces live in the app.
- **Remote Screen Lock** via Android `DevicePolicyManager`.

### Live USB OLED Mirror (`mac_oled_viewer.py` — Windows / macOS / Linux)
- Streams the live 128×64 OLED framebuffer over USB Serial (`\nNW!`) to `http://127.0.0.1:8765` with keyboard/click controls (`A`/`←`, `S`/`Enter`, `D`/`→`, `W`/`Backspace`, `E`) — auto-detects ESP32-C3 serial ports across macOS, Linux, and Windows so you can develop and test the watch UI without soldering buttons or OLED first.

---

## Hardware & Pinout (ESP32-C3 Super Mini)

| Component | Connection | Notes |
| --- | --- | --- |
| **1.3" I2C OLED** (`0x3C`) | `SDA → GPIO 0`, `SCL → GPIO 1` | SSD1306 / SH1106 128×64 |
| **DS3231 RTC** (`0x68`) | `SDA → GPIO 0`, `SCL → GPIO 1` | Shares I2C bus; optional fallback clock |
| **Left / Up Button** | `GPIO 10 → GND` | `INPUT_PULLUP` |
| **Select / OK Button** | `GPIO 20 → GND` | `INPUT_PULLUP` |
| **Right / Down Button** | `GPIO 21 → GND` | `INPUT_PULLUP` |
| **Future Expansion** | MPU6050 (`0x69`), Vibration Motor, Piezo Buzzer | Gesture & haptic hooks ready in firmware |

---

## Repository Structure

```text
.
├── nwatch-source/        # ESP32-C3 PlatformIO firmware (NimBLE GATT + HID, Watch OS)
├── nwatch_app/           # Flutter Android companion app
├── mac_oled_viewer.py    # Live USB Serial 128x64 OLED mirror & keyboard controller
├── sketch.ino            # Wokwi simulator sketch
└── diagram.json          # Wokwi circuit diagram
```

---

## Quick Start

### 1. Flash Watch Firmware (PlatformIO)
```bash
cd nwatch-source
pio run -t upload
```

### 2. Run Live USB OLED Viewer (Optional — Windows / macOS / Linux)
```bash
pip install pyserial
python3 mac_oled_viewer.py
# Open http://127.0.0.1:8765 in your browser
```

### 3. Build & Install Android App (Flutter)
```bash
cd nwatch_app
flutter pub get
flutter build apk --release
flutter install
```

---

## Credits & License

- Watch firmware in `nwatch-source/` is built on top of **NWatch** by Zak Kemble and **nwatch-esp32c3** by Huy Vector, licensed under **GPLv3** (see `nwatch-source/License.txt`).
- Custom ESP32-C3 firmware extensions, BLE companion protocol, macOS USB OLED mirror, and Flutter Android app by **Nilayansh**.
