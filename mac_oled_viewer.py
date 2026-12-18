#!/usr/bin/env python3
"""
NWatch C3 Live Mac OLED Viewer & Keyboard Controller (Browser Canvas Edition).
Mirrors the 128x64 framebuffer streamed over USB Serial (\nNW!<inv><1024B>)
and sends keyboard button presses back to the ESP32-C3.
"""
import glob
import http.server
import json
import sys
import threading
import urllib.parse

import serial
import serial.tools.list_ports

W, H = 128, 64
HDR = b"\nNW!"
PORT = 8765

latest_lock = threading.Lock()
latest_frame = bytes(1024)
latest_inv = False
ser_handle = None


def find_port():
    if len(sys.argv) > 1:
        return sys.argv[1]
    ports = list(serial.tools.list_ports.comports())
    for p in ports:
        desc = f"{p.device} {p.description} {p.manufacturer or ''}".lower()
        if any(k in desc for k in ("usbmodem", "ttyacm", "ttyusb", "espressif", "jtag", "cp210", "ch340")):
            return p.device
    candidates = sorted(
        glob.glob("/dev/cu.usbmodem*")
        + glob.glob("/dev/cu.usbserial*")
        + glob.glob("/dev/cu.SLAB*")
        + glob.glob("/dev/ttyACM*")
        + glob.glob("/dev/ttyUSB*")
    )
    if candidates:
        return candidates[0]
    return ports[0].device if ports else None


def reader_loop(ser):
    global latest_frame, latest_inv
    buf = bytearray()
    while True:
        try:
            chunk = ser.read(2048)
            if not chunk:
                continue
            buf.extend(chunk)
            while True:
                idx = buf.find(HDR)
                if idx < 0:
                    if len(buf) > 4:
                        del buf[:-4]
                    break
                if len(buf) < idx + 5 + 1024:
                    if idx > 0:
                        del buf[:idx]
                    break
                inv = buf[idx + 4] != 0
                frame = bytes(buf[idx + 5 : idx + 5 + 1024])
                del buf[: idx + 5 + 1024]
                with latest_lock:
                    latest_frame = frame
                    latest_inv = inv
        except Exception:
            break


HTML = """<!doctype html>
<html>
<head>
<meta charset="utf-8">
<title>NWatch C3 Live OLED</title>
<style>
  body { background:#181818; color:#f9f6ee; font-family: ui-monospace, monospace; display:flex; flex-direction:column; align-items:center; justify-content:center; min-height:100vh; margin:0; }
  canvas { border:3px solid #83e1ec; border-radius:10px; image-rendering: pixelated; width:384px; height:192px; background:#081014; box-shadow:0 12px 40px rgba(0,0,0,0.6); }
  .bar { margin-top:16px; display:flex; gap:10px; flex-wrap:wrap; justify-content:center; }
  button { background:#2c2c2c; color:#f9f6ee; border:2px solid #83e1ec; border-radius:10px; padding:10px 14px; font-weight:700; cursor:pointer; font-family:inherit; }
  button:active { background:#83e1ec; color:#081014; }
  .hint { margin-top:10px; opacity:0.75; font-size:13px; }
</style>
</head>
<body>
  <h2>NWATCH C3 — LIVE USB OLED</h2>
  <canvas id="oled" width="128" height="64"></canvas>
  <div class="bar">
    <button onclick="sendKey('a')">◀ UP (A / ←)</button>
    <button onclick="sendKey('s')">● OK (S / Enter)</button>
    <button onclick="sendKey('d')">▶ DN (D / →)</button>
    <button onclick="sendKey('w')">↩ BACK (W / Backspace)</button>
    <button onclick="sendKey('e')">♫ MEDIA (E)</button>
  </div>
  <div class="hint">Click anywhere on this page and use Arrow keys / Enter / Backspace or A S D W E</div>
<script>
const canvas = document.getElementById('oled');
const ctx = canvas.getContext('2d');
const img = ctx.createImageData(128, 64);

function sendKey(k) {
  fetch('/key?k=' + encodeURIComponent(k));
}

window.addEventListener('keydown', (e) => {
  const map = {
    ArrowLeft: 'a', ArrowUp: 'a', a: 'a', A: 'a',
    Enter: 's', ' ': 's', s: 's', S: 's',
    ArrowRight: 'd', ArrowDown: 'd', d: 'd', D: 'd',
    Backspace: 'w', Escape: 'w', w: 'w', W: 'w',
    q: 'q', Q: 'q', e: 'e', E: 'e'
  };
  if (map[e.key]) {
    e.preventDefault();
    sendKey(map[e.key]);
  }
});

async function poll() {
  try {
    const res = await fetch('/frame');
    const inv = res.headers.get('X-Inv') === '1';
    const buf = new Uint8Array(await res.arrayBuffer());
    if (buf.length === 1024) {
      const d = img.data;
      for (let y = 0; y < 64; y++) {
        const p = y >> 3;
        const bit = 1 << (y & 7);
        for (let x = 0; x < 128; x++) {
          const on = ((buf[p * 128 + x] & bit) !== 0) !== inv;
          const o = (y * 128 + x) * 4;
          d[o]   = on ? 131 : 8;
          d[o+1] = on ? 225 : 16;
          d[o+2] = on ? 236 : 20;
          d[o+3] = 255;
        }
      }
      ctx.putImageData(img, 0, 0);
    }
  } catch (_) {}
  setTimeout(poll, 35);
}
poll();
</script>
</body>
</html>
"""


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def do_GET(self):
        if self.path == "/":
            body = HTML.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        elif self.path == "/frame":
            with latest_lock:
                frame = latest_frame
                inv = latest_inv
            self.send_response(200)
            self.send_header("Content-Type", "application/octet-stream")
            self.send_header("X-Inv", "1" if inv else "0")
            self.send_header("Content-Length", str(len(frame)))
            self.end_headers()
            self.wfile.write(frame)
        elif self.path.startswith("/key"):
            qs = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
            k = qs.get("k", [""])[0][:1]
            if k and ser_handle is not None:
                try:
                    ser_handle.write(k.encode("ascii"))
                except Exception:
                    pass
            self.send_response(204)
            self.end_headers()
        else:
            self.send_response(404)
            self.end_headers()


if __name__ == "__main__":
    p = find_port()
    if not p:
        print("No ESP32-C3 USB serial port found (pass port explicitly, e.g. COM5 or /dev/ttyACM0).")
        sys.exit(1)
    ser_handle = serial.Serial(p, 115200, timeout=0.05, dsrdtr=False, rtscts=False)
    ser_handle.dtr = True
    ser_handle.rts = False
    threading.Thread(target=reader_loop, args=(ser_handle,), daemon=True).start()
    print(f"NWatch C3 OLED Viewer running at http://127.0.0.1:{PORT} (port {p})")
    http.server.ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
