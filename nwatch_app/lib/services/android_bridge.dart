import 'dart:async';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class InstalledAppInfo {
  final String packageName;
  final String appName;
  const InstalledAppInfo({required this.packageName, required this.appName});
}

class IncomingPhoneAlert {
  final String packageName;
  final String appName;
  final String title;
  final String message;
  final int category;

  const IncomingPhoneAlert({
    required this.packageName,
    required this.appName,
    required this.title,
    required this.message,
    required this.category,
  });
}

class IncomingMediaInfo {
  final String title;
  final String artist;
  const IncomingMediaInfo({required this.title, required this.artist});
}

class AndroidBridge {
  static const _method = MethodChannel('com.nilayansh.watch/bridge');
  static const _events = EventChannel('com.nilayansh.watch/events');

  static const _kForwardEnabled = 'forward_notifications';
  static const _kMediaSyncEnabled = 'sync_media_info';
  static const _kAllowedPkgs = 'allowed_packages';

  bool forwardEnabled = true;
  bool mediaSyncEnabled = true;
  Set<String> allowedPackages = {};

  final _alertController = StreamController<IncomingPhoneAlert>.broadcast();
  final _mediaController = StreamController<IncomingMediaInfo>.broadcast();
  StreamSubscription? _eventSub;

  Stream<IncomingPhoneAlert> get alerts => _alertController.stream;
  Stream<IncomingMediaInfo> get mediaUpdates => _mediaController.stream;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    forwardEnabled = prefs.getBool(_kForwardEnabled) ?? true;
    mediaSyncEnabled = prefs.getBool(_kMediaSyncEnabled) ?? true;
    allowedPackages = (prefs.getStringList(_kAllowedPkgs) ?? const []).toSet();

    _eventSub ??= _events.receiveBroadcastStream().listen((dynamic raw) {
      if (raw is! Map) return;
      final type = raw['type']?.toString();
      if (type == 'notification') {
        _alertController.add(IncomingPhoneAlert(
          packageName: raw['packageName']?.toString() ?? '',
          appName: raw['appName']?.toString() ?? 'App',
          title: raw['title']?.toString() ?? '',
          message: raw['message']?.toString() ?? '',
          category: (raw['category'] as num?)?.toInt() ?? 0,
        ));
      } else if (type == 'media') {
        _mediaController.add(IncomingMediaInfo(
          title: raw['title']?.toString() ?? '',
          artist: raw['artist']?.toString() ?? '',
        ));
      }
    });
  }

  Future<void> setForwardEnabled(bool v) async {
    forwardEnabled = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kForwardEnabled, v);
  }

  Future<void> setMediaSyncEnabled(bool v) async {
    mediaSyncEnabled = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kMediaSyncEnabled, v);
  }

  Future<void> togglePackage(String pkg, bool allow) async {
    if (allow) {
      allowedPackages.add(pkg);
    } else {
      allowedPackages.remove(pkg);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kAllowedPkgs, allowedPackages.toList());
  }

  Future<bool> isNotificationAccessEnabled() async {
    try {
      return await _method.invokeMethod<bool>('isNotificationAccessEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openNotificationAccessSettings() async {
    await _method.invokeMethod('openNotificationAccessSettings');
  }

  Future<List<InstalledAppInfo>> getInstalledApps() async {
    try {
      final list = await _method.invokeMethod<List<dynamic>>('getInstalledApps') ?? [];
      return list.whereType<Map>().map((m) {
        return InstalledAppInfo(
          packageName: m['packageName']?.toString() ?? '',
          appName: m['appName']?.toString() ?? '',
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<int> getPhoneBattery() async {
    try {
      return await _method.invokeMethod<int>('getPhoneBattery') ?? -1;
    } catch (_) {
      return -1;
    }
  }

  Future<void> ringFindPhone() async {
    await _method.invokeMethod('ringFindPhone');
  }

  Future<void> stopFindPhone() async {
    await _method.invokeMethod('stopFindPhone');
  }

  Future<void> sendMediaControl(int code) async {
    await _method.invokeMethod('sendMediaControl', {'code': code});
  }

  Future<bool> isLockAdminEnabled() async {
    try {
      return await _method.invokeMethod<bool>('isLockAdminEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> requestLockAdmin() async {
    try {
      await _method.invokeMethod('requestLockAdmin');
    } catch (_) {}
  }

  Future<bool> lockDevice() async {
    try {
      return await _method.invokeMethod<bool>('lockDevice') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<({double lat, double lon})?> getCoarseLocation() async {
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getCoarseLocation');
      if (res == null) return null;
      final lat = (res['lat'] as num?)?.toDouble();
      final lon = (res['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      return (lat: lat, lon: lon);
    } catch (_) {
      return null;
    }
  }

  void dispose() {
    _eventSub?.cancel();
    _alertController.close();
    _mediaController.close();
  }
}
