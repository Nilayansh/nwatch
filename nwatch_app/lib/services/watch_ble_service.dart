import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WatchStatusSnapshot {
  final DateTime watchTime;
  final int watchface;
  final bool invert;
  final int brightness;
  final int sleepSetting;
  final bool alarmOn;
  final int alarmH;
  final int alarmM;
  final bool rtcOk;
  final double? tempC;
  final int eventSeq;
  final int eventCode;

  const WatchStatusSnapshot({
    required this.watchTime,
    required this.watchface,
    required this.invert,
    required this.brightness,
    required this.sleepSetting,
    required this.alarmOn,
    required this.alarmH,
    required this.alarmM,
    required this.rtcOk,
    required this.tempC,
    required this.eventSeq,
    required this.eventCode,
  });

  static WatchStatusSnapshot? fromBytes(List<int> b) {
    if (b.length < 17) return null;
    final year = b[0] | (b[1] << 8);
    final month = b[2].clamp(1, 12);
    final day = b[3].clamp(1, 31);
    final hour = b[4].clamp(0, 23);
    final minute = b[5].clamp(0, 59);
    final second = b[6].clamp(0, 59);
    int rawTemp = b[15] | (b[16] << 8);
    if (rawTemp >= 32768) rawTemp -= 65536;
    final double? temp = rawTemp == -32768 ? null : rawTemp / 100.0;
    return WatchStatusSnapshot(
      watchTime: DateTime(year < 2020 ? 2024 : year, month, day, hour, minute, second),
      watchface: b[7],
      invert: b[8] != 0,
      brightness: b[9],
      sleepSetting: b[10],
      alarmOn: b[11] != 0,
      alarmH: b[12],
      alarmM: b[13],
      rtcOk: b[14] != 0,
      tempC: temp,
      eventSeq: b.length >= 19 ? b[17] : 0,
      eventCode: b.length >= 19 ? b[18] : 0,
    );
  }
}

class WatchBleService extends ChangeNotifier {
  static final Guid svcUuid = Guid('a1b20001-6f3c-4e8a-9d12-8b7c6e5f4a01');
  static final Guid rxUuid = Guid('a1b20002-6f3c-4e8a-9d12-8b7c6e5f4a01');
  static final Guid txUuid = Guid('a1b20003-6f3c-4e8a-9d12-8b7c6e5f4a01');

  BluetoothDevice? _device;
  BluetoothCharacteristic? _rxChar;
  BluetoothCharacteristic? _txChar;

  StreamSubscription? _scanSub;
  StreamSubscription? _connSub;
  StreamSubscription? _txSub;

  bool scanning = false;
  bool connecting = false;
  bool connected = false;
  String statusLabel = 'Sleeping (Tap Scan)';
  WatchStatusSnapshot? status;
  List<ScanResult> discovered = [];

  int _lastHandledEventSeq = -1;
  bool _userDisconnected = false;
  Timer? _reconnectTimer;
  VoidCallback? onFindPhoneEvent;
  VoidCallback? onAckNoticeEvent;
  ValueChanged<int>? onMediaControlEvent;
  VoidCallback? onLockDeviceEvent;
  VoidCallback? onConnectedCallback;

  Future<bool> ensureBlePermissions() async {
    final reqs = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    return reqs[Permission.bluetoothConnect]?.isGranted != false;
  }

  Future<void> autoConnect() async {
    if (connected || connecting || scanning || _userDisconnected) return;
    final perm = await Permission.bluetoothConnect.status;
    if (!perm.isGranted) return;

    try {
      final sys = await FlutterBluePlus.systemDevices([svcUuid]);
      for (final d in sys) {
        if (d.platformName.toLowerCase().contains('nwatch') || sys.length == 1) {
          await connectTo(d);
          return;
        }
      }
      final prefs = await SharedPreferences.getInstance();
      final savedId = prefs.getString('last_watch_id');
      if (savedId != null && savedId.isNotEmpty) {
        await startScan(timeoutSeconds: 5);
      }
    } catch (_) {}
  }

  void _scheduleReconnect() {
    if (_userDisconnected) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (connected || _userDisconnected) {
        _reconnectTimer?.cancel();
        return;
      }
      autoConnect();
    });
  }

  Future<void> startScan({int timeoutSeconds = 8}) async {
    _userDisconnected = false;
    _reconnectTimer?.cancel();
    if (scanning) return;
    final ok = await ensureBlePermissions();
    if (!ok) {
      statusLabel = 'Grant Bluetooth permission';
      notifyListeners();
      return;
    }

    discovered = [];
    scanning = true;
    statusLabel = 'Checking connected devices...';
    notifyListeners();

    try {
      final sys = await FlutterBluePlus.systemDevices([svcUuid]);
      for (final d in sys) {
        if (d.platformName.toLowerCase().contains('nwatch') || sys.length == 1) {
          scanning = false;
          await connectTo(d);
          return;
        }
      }
    } catch (_) {}

    statusLabel = 'Scanning for NWatch C3...';
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final savedId = prefs.getString('last_watch_id');

    try {
      await _scanSub?.cancel();
      _scanSub = FlutterBluePlus.scanResults.listen((results) {
        discovered = results
            .where((r) => r.device.platformName.isNotEmpty)
            .toList()
          ..sort((a, b) => b.rssi.compareTo(a.rssi));
        // Auto-connect if we spot NWatch C3 or saved watch ID
        for (final r in results) {
          if (r.device.platformName.toLowerCase().contains('nwatch') ||
              (savedId != null && r.device.remoteId.str == savedId)) {
            stopScan();
            connectTo(r.device);
            break;
          }
        }
        notifyListeners();
      }, onError: (_) {});

      await FlutterBluePlus.startScan(timeout: Duration(seconds: timeoutSeconds));
    } catch (_) {
    } finally {
      scanning = false;
      if (!connected && !connecting) {
        statusLabel = discovered.isEmpty ? 'No watches nearby' : 'Pick your watch below';
      }
      notifyListeners();
    }
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
    scanning = false;
    notifyListeners();
  }

  Future<void> connectTo(BluetoothDevice dev) async {
    if (connecting) return;
    connecting = true;
    statusLabel = 'Connecting to ${dev.platformName}...';
    notifyListeners();

    try {
      await dev.connect(license: License.nonprofit, timeout: const Duration(seconds: 10));
      _device = dev;

      await _connSub?.cancel();
      _connSub = dev.connectionState.listen((state) {
        if (state == BluetoothConnectionState.disconnected) {
          connected = false;
          _rxChar = null;
          _txChar = null;
          statusLabel = _userDisconnected ? 'Disconnected' : 'Out of range — reconnecting...';
          notifyListeners();
          _scheduleReconnect();
        }
      }, onError: (_) {});

      final services = await dev.discoverServices();
      for (final s in services) {
        if (s.uuid == svcUuid) {
          for (final c in s.characteristics) {
            if (c.uuid == rxUuid) _rxChar = c;
            if (c.uuid == txUuid) _txChar = c;
          }
        }
      }

      if (_rxChar == null) {
        statusLabel = 'Companion service not found';
        await dev.disconnect();
        connecting = false;
        notifyListeners();
        return;
      }

      if (_txChar != null) {
        await _txChar!.setNotifyValue(true);
        await _txSub?.cancel();
        _txSub = _txChar!.lastValueStream.listen(_onStatusBytes, onError: (_) {});
        final initial = await _txChar!.read();
        _onStatusBytes(initial);
      }

      _reconnectTimer?.cancel();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('last_watch_id', dev.remoteId.str);

      connected = true;
      connecting = false;
      statusLabel = 'Connected to ${dev.platformName}';
      notifyListeners();

      await requestStatus();
      onConnectedCallback?.call();
    } catch (e) {
      connecting = false;
      connected = false;
      statusLabel = 'Connect failed';
      notifyListeners();
    }
  }

  void _onStatusBytes(List<int> bytes) {
    final snap = WatchStatusSnapshot.fromBytes(bytes);
    if (snap == null) return;
    status = snap;
    if (snap.eventSeq != _lastHandledEventSeq && _lastHandledEventSeq != -1) {
      if (snap.eventCode == 1) onFindPhoneEvent?.call();
      if (snap.eventCode == 2) onAckNoticeEvent?.call();
      if (snap.eventCode >= 3 && snap.eventCode <= 8) onMediaControlEvent?.call(snap.eventCode);
      if (snap.eventCode == 9) onLockDeviceEvent?.call();
    }
    _lastHandledEventSeq = snap.eventSeq;
    notifyListeners();
  }

  Future<void> disconnect() async {
    _userDisconnected = true;
    _reconnectTimer?.cancel();
    try {
      await _device?.disconnect();
    } catch (_) {}
    connected = false;
    _rxChar = null;
    _txChar = null;
    statusLabel = 'Disconnected';
    notifyListeners();
  }

  Future<void> _write(List<int> bytes) async {
    final rx = _rxChar;
    if (rx == null || !connected) return;
    try {
      await rx.write(bytes, withoutResponse: rx.properties.writeWithoutResponse);
    } catch (_) {}
  }

  Future<void> syncTime() async {
    final now = DateTime.now();
    await _write([
      0x01,
      now.year & 0xFF,
      (now.year >> 8) & 0xFF,
      now.month,
      now.day,
      now.hour,
      now.minute,
      now.second,
    ]);
  }

  Future<void> sendNotification({
    required int category,
    required String app,
    required String title,
    required String message,
  }) async {
    final a = utf8.encode(app).take(48).toList();
    final t = utf8.encode(title).take(72).toList();
    final m = utf8.encode(message).take(180).toList();
    await _write([0x02, category & 0xFF, 0, a.length, t.length, m.length, ...a, ...t, ...m]);
  }

  Future<void> setWatchface(int index) => _write([0x03, index & 0xFF]);

  Future<void> setDisplay({required bool invert, required int brightness, required int sleepSetting}) =>
      _write([0x04, invert ? 1 : 0, brightness.clamp(0, 3), sleepSetting.clamp(0, 5)]);

  Future<void> setAlarm({required bool on, required int hour, required int minute}) =>
      _write([0x05, on ? 1 : 0, hour.clamp(0, 23), minute.clamp(0, 59)]);

  Future<void> requestStatus() => _write([0x06]);

  Future<void> wakeScreen() => _write([0x07]);

  Future<void> setNote(String text) async {
    final bytes = utf8.encode(text).take(180).toList();
    await _write([0x08, bytes.length, ...bytes]);
  }

  Future<void> setMediaInfo(String title, String artist) async {
    final t = utf8.encode(title).take(48).toList();
    final a = utf8.encode(artist).take(48).toList();
    await _write([0x09, t.length, a.length, ...t, ...a]);
  }

  Future<void> setPhoneEnv({required int phoneBatt, required int weatherTempC, required int weatherCond}) =>
      _write([0x0A, phoneBatt.clamp(0, 255), weatherTempC & 0xFF, weatherCond.clamp(0, 5)]);

  Future<void> sendArt64x32(Uint8List bytes256) async {
    if (bytes256.length != 256) return;
    await _write([0x0B, 0, ...bytes256.sublist(0, 128)]);
    await Future.delayed(const Duration(milliseconds: 40));
    await _write([0x0B, 1, ...bytes256.sublist(128, 256)]);
  }

  @override
  void dispose() {
    _reconnectTimer?.cancel();
    _scanSub?.cancel();
    _connSub?.cancel();
    _txSub?.cancel();
    super.dispose();
  }
}
