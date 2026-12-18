import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/android_bridge.dart';
import 'services/watch_ble_service.dart';
import 'services/weather_service.dart';
import 'theme/cyberdeck_theme.dart';

void main() {
  runApp(const NWatchDeckApp());
}

class NWatchDeckApp extends StatelessWidget {
  const NWatchDeckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NWatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: DeckPalette.cream,
        colorScheme: ColorScheme.fromSeed(seedColor: DeckPalette.ochre),
        useMaterial3: true,
      ),
      home: const SplashIntro(),
    );
  }
}

class SplashIntro extends StatefulWidget {
  const SplashIntro({super.key});

  @override
  State<SplashIntro> createState() => _SplashIntroState();
}

class _SplashIntroState extends State<SplashIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1650))..forward();
    _scale = CurvedAnimation(parent: _ctrl, curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack));
    _progress = CurvedAnimation(parent: _ctrl, curve: const Interval(0.2, 0.95, curve: Curves.easeInOut));

    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 320),
            pageBuilder: (_, _, _) => const CyberdeckHome(),
            transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DotMatrixBackground(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ScaleTransition(
              scale: _scale,
              child: CyberdeckCard(
                color: DeckPalette.ochre,
                showBrackets: true,
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NWatchLogo(size: 62),
                        SizedBox(width: 12),
                        CozyCyberMascot(connected: true),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'NWATCH',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: DeckPalette.ink,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: DeckPalette.ink,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'C3 // COZY CYBERDECK',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: DeckPalette.cyan,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    AnimatedBuilder(
                      animation: _progress,
                      builder: (_, _) => Container(
                        width: 180,
                        height: 14,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: DeckPalette.softWhite,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: DeckPalette.ink, width: 2),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: _progress.value.clamp(0.05, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: DeckPalette.cyan,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CyberdeckHome extends StatefulWidget {
  const CyberdeckHome({super.key});

  @override
  State<CyberdeckHome> createState() => _CyberdeckHomeState();
}

class _CyberdeckHomeState extends State<CyberdeckHome> with WidgetsBindingObserver {
  final WatchBleService ble = WatchBleService();
  final AndroidBridge bridge = AndroidBridge();

  int _tab = 0;
  bool _notifAccess = false;
  bool _lockAdmin = false;
  bool _ringingPhone = false;
  int _phoneBatt = -1;
  List<InstalledAppInfo> _installedApps = [];
  String _appQuery = '';
  bool _onlyEnabledApps = false;

  // Studio controllers
  final TextEditingController _noteCtrl = TextEditingController(
    text: 'COFFEE + CODE AT 4PM',
  );
  final Uint8List _artBytes = Uint8List(256); // 64x32 (64 cols * 4 pages)
  final List<Uint8List> _artUndo = [];
  final List<Uint8List> _artRedo = [];
  bool _eraseMode = false;
  int _brushSize = 1; // 1, 2, or 3
  bool _drawingOnCanvas = false;
  int? _lastDrawX;
  int? _lastDrawY;

  void _pushArtHistory() {
    _artUndo.add(Uint8List.fromList(_artBytes));
    if (_artUndo.length > 40) {
      _artUndo.removeAt(0);
    }
    _artRedo.clear();
  }

  void _undoArt() {
    if (_artUndo.isEmpty) return;
    setState(() {
      _artRedo.add(Uint8List.fromList(_artBytes));
      _artBytes.setAll(0, _artUndo.removeLast());
    });
  }

  void _redoArt() {
    if (_artRedo.isEmpty) return;
    setState(() {
      _artUndo.add(Uint8List.fromList(_artBytes));
      _artBytes.setAll(0, _artRedo.removeLast());
    });
  }

  // Local optimistic UI states
  int _brightness = 1;
  bool _invert = false;
  int _sleepIdx = 5;
  bool _alarmOn = false;
  int _alarmH = 7;
  int _alarmM = 0;

  // Live weather state (fetched by city via Open-Meteo)
  final TextEditingController _cityCtrl = TextEditingController(text: 'Delhi');
  int _weatherTemp = -128;
  int _weatherCond = 0;
  String _weatherCondLabel = '--';
  String _weatherCityResolved = '';
  bool _fetchingWeather = false;

  StreamSubscription? _alertSub;
  StreamSubscription? _mediaSub;

  static const _faceNames = [
    'NORMAL',
    'SCAN',
    'ANALOG',
    'PIXEL',
    'MINIMAL',
    'DATA',
    'RAIN',
    'MATRIX',
    'CLOCK',
    'BIGTIME',
    'CUBE',
  ];

  static const _sleepLabels = ['5S', '10S', '20S', '5M', '10M', 'ALWAYS'];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _seedDefaultArt(0);
    _boot();
  }

  Future<void> _boot() async {
    // Let the splash FadeTransition finish smoothly before heavy platform calls.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    await bridge.init();
    final prefs = await SharedPreferences.getInstance();
    final savedCity = prefs.getString('weather_city');
    if (savedCity != null && savedCity.isNotEmpty) _cityCtrl.text = savedCity;
    _notifAccess = await bridge.isNotificationAccessEnabled();
    _lockAdmin = await bridge.isLockAdminEnabled();
    _phoneBatt = await bridge.getPhoneBattery();
    _refreshWeather(pushToWatch: false);

    ble.addListener(_onBleChanged);
    ble.onFindPhoneEvent = () async {
      await bridge.ringFindPhone();
      if (mounted) setState(() => _ringingPhone = true);
    };
    ble.onAckNoticeEvent = () {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Watch acknowledged notification')),
      );
    };
    ble.onMediaControlEvent = (code) {
      bridge.sendMediaControl(code);
    };
    ble.onLockDeviceEvent = () async {
      final ok = await bridge.lockDevice();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enable Phone Lock permission in Deck tab first')),
        );
      }
    };
    ble.onConnectedCallback = () async {
      await ble.syncTime();
      final batt = await bridge.getPhoneBattery();
      if (_weatherTemp != -128 || batt >= 0) {
        await ble.setPhoneEnv(
          phoneBatt: batt < 0 ? 255 : batt,
          weatherTempC: _weatherTemp,
          weatherCond: _weatherCond,
        );
      }
    };
    ble.autoConnect();

    _alertSub = bridge.alerts.listen((alert) {
      if (!bridge.forwardEnabled || !ble.connected) return;
      if (!bridge.allowedPackages.contains(alert.packageName)) return;
      ble.sendNotification(
        category: alert.category,
        app: alert.appName,
        title: alert.title,
        message: alert.message,
      );
    });

    _mediaSub = bridge.mediaUpdates.listen((media) {
      if (!bridge.mediaSyncEnabled || !ble.connected) return;
      ble.setMediaInfo(media.title, media.artist);
    });

    if (mounted) setState(() {});

    // Load installed apps list in background without delaying home UI.
    final apps = await bridge.getInstalledApps();
    if (mounted) setState(() => _installedApps = apps);
  }

  void _onBleChanged() {
    final st = ble.status;
    if (st != null) {
      _brightness = st.brightness;
      _invert = st.invert;
      _sleepIdx = st.sleepSetting;
      _alarmOn = st.alarmOn;
      _alarmH = st.alarmH;
      _alarmM = st.alarmM;
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      final access = await bridge.isNotificationAccessEnabled();
      final lockAdm = await bridge.isLockAdminEnabled();
      final batt = await bridge.getPhoneBattery();
      if (mounted) {
        setState(() {
          _notifAccess = access;
          _lockAdmin = lockAdm;
          _phoneBatt = batt;
        });
      }
      ble.autoConnect();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _alertSub?.cancel();
    _mediaSub?.cancel();
    ble.removeListener(_onBleChanged);
    ble.dispose();
    bridge.dispose();
    _noteCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshWeather({required bool pushToWatch}) async {
    if (_fetchingWeather) return;
    final city = _cityCtrl.text.trim();
    if (city.isEmpty) return;
    setState(() => _fetchingWeather = true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('weather_city', city);

    final wx = await WeatherService.fetchByCity(city);
    final batt = await bridge.getPhoneBattery();
    if (!mounted) return;
    setState(() {
      _fetchingWeather = false;
      _phoneBatt = batt;
      if (wx != null) {
        _weatherTemp = wx.tempC;
        _weatherCond = wx.condCode;
        _weatherCondLabel = wx.condLabel;
        _weatherCityResolved = wx.resolvedName;
      }
    });
    if (pushToWatch && ble.connected) {
      await ble.setPhoneEnv(
        phoneBatt: batt < 0 ? 255 : batt,
        weatherTempC: _weatherTemp,
        weatherCond: _weatherCond,
      );
    }
  }

  Future<void> _refreshWeatherGps({required bool pushToWatch}) async {
    if (_fetchingWeather) return;
    setState(() => _fetchingWeather = true);
    await Permission.locationWhenInUse.request();
    final coords = await bridge.getCoarseLocation();
    if (coords == null) {
      if (mounted) {
        setState(() => _fetchingWeather = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enable Location/GPS or type a city')),
        );
      }
      return;
    }
    final wx = await WeatherService.fetchByCoords(coords.lat, coords.lon, label: 'GPS');
    final batt = await bridge.getPhoneBattery();
    if (!mounted) return;
    setState(() {
      _fetchingWeather = false;
      _phoneBatt = batt;
      if (wx != null) {
        _weatherTemp = wx.tempC;
        _weatherCond = wx.condCode;
        _weatherCondLabel = wx.condLabel;
        _weatherCityResolved = 'GPS';
        _cityCtrl.text = 'GPS';
      }
    });
    if (pushToWatch && ble.connected && _weatherTemp != -128) {
      await ble.setPhoneEnv(
        phoneBatt: batt < 0 ? 255 : batt,
        weatherTempC: _weatherTemp,
        weatherCond: _weatherCond,
      );
    }
  }

  void _setArtPx(int x, int y, bool on) {
    if (x < 0 || x >= 64 || y < 0 || y >= 32) return;
    final idx = (y >> 3) * 64 + x;
    final mask = 1 << (y & 7);
    if (on) {
      _artBytes[idx] |= mask;
    } else {
      _artBytes[idx] &= ~mask;
    }
  }

  void _stampBrush(int cx, int cy, int radius, bool on) {
    for (int dy = -radius; dy <= radius; dy++) {
      for (int dx = -radius; dx <= radius; dx++) {
        _setArtPx(cx + dx, cy + dy, on);
      }
    }
  }

  void _drawLineOnArt(int x0, int y0, int x1, int y1, int radius, bool on) {
    int dx = (x1 - x0).abs();
    int sx = x0 < x1 ? 1 : -1;
    int dy = -(y1 - y0).abs();
    int sy = y0 < y1 ? 1 : -1;
    int err = dx + dy;
    while (true) {
      _stampBrush(x0, y0, radius, on);
      if (x0 == x1 && y0 == y1) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x0 += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y0 += sy;
      }
    }
  }

  void _seedDefaultArt(int preset) {
    _artBytes.fillRange(0, 256, 0);
    if (preset == 0) {
      // Full clean Smiley using dart:math
      for (int a = 0; a < 360; a += 4) {
        final rad = a * math.pi / 180.0;
        _setArtPx((32 + 12 * math.cos(rad)).round(), (16 + 12 * math.sin(rad)).round(), true);
      }
      _stampBrush(27, 12, 1, true);
      _stampBrush(37, 12, 1, true);
      for (int a = 25; a <= 155; a += 6) {
        final rad = a * math.pi / 180.0;
        _setArtPx((32 + 6 * math.cos(rad)).round(), (17 + 5 * math.sin(rad)).round(), true);
      }
    } else if (preset == 1) {
      // Heart
      for (int y = 0; y < 32; y++) {
        for (int x = 0; x < 64; x++) {
          final nx = (x - 32) / 10.0;
          final ny = (15 - y) / 10.0;
          final eq = nx * nx + ny * ny - 1;
          if (eq * eq * eq - nx * nx * ny * ny * ny <= 0) _setArtPx(x, y, true);
        }
      }
    } else if (preset == 2) {
      // Cyber Skull
      for (int y = 5; y <= 21; y++) {
        for (int x = 22; x <= 42; x++) {
          if ((x - 32) * (x - 32) + (y - 13) * (y - 13) <= 100) _setArtPx(x, y, true);
        }
      }
      _stampBrush(27, 13, 2, false);
      _stampBrush(37, 13, 2, false);
      _setArtPx(32, 17, false);
      _setArtPx(31, 18, false);
      _setArtPx(33, 18, false);
      for (int x = 26; x <= 38; x += 3) {
        for (int y = 22; y <= 26; y++) {
          _setArtPx(x, y, true);
          _setArtPx(x + 1, y, true);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DotMatrixBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              if (_ringingPhone) _buildFindPhoneBanner(),
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  children: [
                    _buildDeckTab(),
                    _buildAlertsTab(),
                    _buildStudioTab(),
                    _buildFacesTab(),
                  ],
                ),
              ),
              _buildBottomNav(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          const NWatchLogo(size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'NWATCH',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: DeckPalette.ink,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: DeckPalette.ink,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'C3//OS',
                        style: TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: DeckPalette.cyan,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  ble.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: DeckPalette.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CyberButton(
            compact: true,
            label: ble.connected ? 'DISCONNECT' : (ble.scanning ? 'SCANNING...' : 'CONNECT'),
            icon: ble.connected ? Icons.bluetooth_connected : Icons.bluetooth_searching,
            color: ble.connected ? DeckPalette.sage : DeckPalette.cyan,
            onPressed: ble.connected
                ? ble.disconnect
                : (ble.scanning ? null : ble.startScan),
          ),
        ],
      ),
    );
  }

  Widget _buildFindPhoneBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: CyberdeckCard(
        color: DeckPalette.terracotta,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            const Icon(Icons.notifications_active, color: DeckPalette.ink),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'WATCH IS PAGING YOUR PHONE!',
                style: TextStyle(fontWeight: FontWeight.w900, color: DeckPalette.ink),
              ),
            ),
            CyberButton(
              compact: true,
              label: 'STOP',
              color: DeckPalette.softWhite,
              onPressed: () async {
                await bridge.stopFindPhone();
                setState(() => _ringingPhone = false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeckTab() {
    final st = ble.status;
    final watchTimeStr = st == null
        ? '--:--:--'
        : '${st.watchTime.hour.toString().padLeft(2, '0')}:${st.watchTime.minute.toString().padLeft(2, '0')}:${st.watchTime.second.toString().padLeft(2, '0')}';
    final tempStr = st?.tempC == null ? '--.- °C' : '${st!.tempC!.toStringAsFixed(1)} °C';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      children: [
        // Hero Mascot + Quick Actions Card
        CyberdeckCard(
          color: DeckPalette.ochre,
          showBrackets: true,
          child: Row(
            children: [
              CozyCyberMascot(connected: ble.connected),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          ble.connected ? 'LINKED & COZY' : 'OFFLINE DECK',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: DeckPalette.ink,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          '${bridge.allowedPackages.length} ARMED',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Watch: $watchTimeStr\nDS3231: $tempStr  •  Phone: ${_phoneBatt >= 0 ? '$_phoneBatt%' : '--'}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: DeckPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        CyberButton(
                          compact: true,
                          label: 'SYNC TIME',
                          icon: Icons.schedule,
                          color: DeckPalette.softWhite,
                          onPressed: ble.connected ? ble.syncTime : null,
                        ),
                        CyberButton(
                          compact: true,
                          label: 'PUSH ENV',
                          icon: Icons.cloud_upload_outlined,
                          color: DeckPalette.sage,
                          onPressed: ble.connected
                              ? () => _refreshWeather(pushToWatch: true)
                              : null,
                        ),
                        if (!_lockAdmin)
                          CyberButton(
                            compact: true,
                            label: 'ENABLE LOCK',
                            icon: Icons.lock_outline,
                            color: DeckPalette.peach,
                            onPressed: bridge.requestLockAdmin,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Scan list if not connected and devices found
        if (!ble.connected && ble.discovered.isNotEmpty) ...[
          CyberdeckCard(
            color: DeckPalette.cyan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '// NEARBY BLE NODES',
                  style: TextStyle(fontWeight: FontWeight.w900, color: DeckPalette.ink),
                ),
                const SizedBox(height: 8),
                ...ble.discovered.take(4).map((r) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r.device.platformName} (${r.rssi} dBm)',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        CyberButton(
                          compact: true,
                          label: 'PAIR',
                          color: DeckPalette.softWhite,
                          onPressed: () => ble.connectTo(r.device),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Modular 2-col status cards: Display & Sleep
        Row(
          children: [
            Expanded(
              child: CyberdeckCard(
                color: DeckPalette.sage,
                showBrackets: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('// DISPLAY', style: TextStyle(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 6),
                    Text('Brightness: ${_brightness + 1}/4', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                    Slider(
                      value: _brightness.toDouble(),
                      min: 0,
                      max: 3,
                      divisions: 3,
                      activeColor: DeckPalette.ink,
                      onChanged: ble.connected
                          ? (v) {
                              setState(() => _brightness = v.round());
                              ble.setDisplay(invert: _invert, brightness: _brightness, sleepSetting: _sleepIdx);
                            }
                          : null,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Invert', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                        Switch(
                          value: _invert,
                          activeThumbColor: DeckPalette.ink,
                          onChanged: ble.connected
                              ? (v) {
                                  setState(() => _invert = v);
                                  ble.setDisplay(invert: _invert, brightness: _brightness, sleepSetting: _sleepIdx);
                                }
                              : null,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CyberdeckCard(
                color: DeckPalette.peach,
                showBrackets: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('// SLEEP', style: TextStyle(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    DropdownButton<int>(
                      value: _sleepIdx.clamp(0, 5),
                      isExpanded: true,
                      dropdownColor: DeckPalette.softWhite,
                      items: List.generate(
                        6,
                        (i) => DropdownMenuItem(
                          value: i,
                          child: Text(_sleepLabels[i], style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                      ),
                      onChanged: ble.connected
                          ? (v) {
                              if (v == null) return;
                              setState(() => _sleepIdx = v);
                              ble.setDisplay(invert: _invert, brightness: _brightness, sleepSetting: _sleepIdx);
                            }
                          : null,
                    ),
                    const SizedBox(height: 8),
                    CyberButton(
                      compact: true,
                      label: 'WAKE OLED',
                      icon: Icons.wb_sunny_outlined,
                      color: DeckPalette.softWhite,
                      onPressed: ble.connected ? ble.wakeScreen : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Live Weather Card (GPS or City)
        CyberdeckCard(
          color: DeckPalette.cyan.withValues(alpha: 0.65),
          showBrackets: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.wb_cloudy_outlined, size: 20, color: DeckPalette.ink),
                  const SizedBox(width: 6),
                  const Text('// WEATHER', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: DeckPalette.softWhite,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: DeckPalette.ink, width: 1.5),
                        ),
                        child: Text(
                          _weatherTemp == -128
                              ? 'NOT SYNCED'
                              : '$_weatherTemp°C • $_weatherCondLabel${_weatherCityResolved.isNotEmpty ? ' • $_weatherCityResolved' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _cityCtrl,
                      decoration: InputDecoration(
                        hintText: 'City (or tap GPS)',
                        filled: true,
                        fillColor: DeckPalette.softWhite,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: DeckPalette.ink, width: 2),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(color: DeckPalette.ink, width: 2.4),
                        ),
                      ),
                      onSubmitted: (_) => _refreshWeather(pushToWatch: ble.connected),
                    ),
                  ),
                  const SizedBox(width: 6),
                  CyberButton(
                    compact: true,
                    label: 'GPS',
                    icon: Icons.my_location,
                    color: DeckPalette.sage,
                    onPressed: _fetchingWeather
                        ? null
                        : () => _refreshWeatherGps(pushToWatch: ble.connected),
                  ),
                  const SizedBox(width: 6),
                  CyberButton(
                    compact: true,
                    label: _fetchingWeather ? '...' : 'SYNC',
                    color: DeckPalette.softWhite,
                    onPressed: _fetchingWeather
                        ? null
                        : () => _refreshWeather(pushToWatch: ble.connected),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Alarm Card
        CyberdeckCard(
          color: DeckPalette.softWhite,
          showBrackets: true,
          child: Row(
            children: [
              const Icon(Icons.alarm, size: 28, color: DeckPalette.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('// WATCH ALARM', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                    Text(
                      '${_alarmH.toString().padLeft(2, '0')}:${_alarmM.toString().padLeft(2, '0')}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
              CyberButton(
                compact: true,
                label: 'SET',
                color: DeckPalette.cyan,
                onPressed: ble.connected
                    ? () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(hour: _alarmH, minute: _alarmM),
                        );
                        if (picked != null) {
                          setState(() {
                            _alarmH = picked.hour;
                            _alarmM = picked.minute;
                          });
                          await ble.setAlarm(on: _alarmOn, hour: _alarmH, minute: _alarmM);
                        }
                      }
                    : null,
              ),
              const SizedBox(width: 8),
              Switch(
                value: _alarmOn,
                activeThumbColor: DeckPalette.ink,
                onChanged: ble.connected
                    ? (v) {
                        setState(() => _alarmOn = v);
                        ble.setAlarm(on: _alarmOn, hour: _alarmH, minute: _alarmM);
                      }
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAlertsTab() {
    final filtered = _installedApps.where((a) {
      if (_onlyEnabledApps && !bridge.allowedPackages.contains(a.packageName)) return false;
      if (_appQuery.isEmpty) return true;
      return a.appName.toLowerCase().contains(_appQuery.toLowerCase()) ||
          a.packageName.toLowerCase().contains(_appQuery.toLowerCase());
    }).toList()
      ..sort((a, b) {
        final aOn = bridge.allowedPackages.contains(a.packageName) ? 0 : 1;
        final bOn = bridge.allowedPackages.contains(b.packageName) ? 0 : 1;
        if (aOn != bOn) return aOn.compareTo(bOn);
        return a.appName.toLowerCase().compareTo(b.appName.toLowerCase());
      });

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: CyberdeckCard(
            color: _notifAccess ? DeckPalette.sage : DeckPalette.peach,
            showBrackets: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _notifAccess ? Icons.verified_user : Icons.notifications_off,
                      color: DeckPalette.ink,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _notifAccess
                            ? 'Notification Bridge Active'
                            : 'Grant Notification Access to forward alerts',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                    if (!_notifAccess)
                      CyberButton(
                        compact: true,
                        label: 'ALLOW',
                        color: DeckPalette.softWhite,
                        onPressed: bridge.openNotificationAccessSettings,
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: bridge.forwardEnabled,
                          activeThumbColor: DeckPalette.ink,
                          onChanged: (v) async {
                            await bridge.setForwardEnabled(v);
                            setState(() {});
                          },
                        ),
                        const Text('Alerts', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Switch(
                          value: bridge.mediaSyncEnabled,
                          activeThumbColor: DeckPalette.ink,
                          onChanged: (v) async {
                            await bridge.setMediaSyncEnabled(v);
                            setState(() {});
                          },
                        ),
                        const Text('Now Playing', style: TextStyle(fontWeight: FontWeight.w800)),
                      ],
                    ),
                    CyberButton(
                      compact: true,
                      label: 'TEST ALERT',
                      color: DeckPalette.ochre,
                      onPressed: ble.connected
                          ? () => ble.sendNotification(
                                category: 4,
                                app: 'NWatch Deck',
                                title: 'Hello Nilayansh!',
                                message: 'Cozy cyberdeck link is working!',
                              )
                          : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Filter installed apps...',
                    prefixIcon: const Icon(Icons.search, color: DeckPalette.ink),
                    filled: true,
                    fillColor: DeckPalette.softWhite,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: DeckPalette.ink, width: 2),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: DeckPalette.ink, width: 2.5),
                    ),
                  ),
                  onChanged: (v) => setState(() => _appQuery = v),
                ),
              ),
              const SizedBox(width: 8),
              CyberButton(
                compact: true,
                label: _onlyEnabledApps ? 'ARMED' : 'ALL',
                color: _onlyEnabledApps ? DeckPalette.cyan : DeckPalette.softWhite,
                onPressed: () => setState(() => _onlyEnabledApps = !_onlyEnabledApps),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: filtered.length,
            itemBuilder: (_, i) {
              final app = filtered[i];
              final allowed = bridge.allowedPackages.contains(app.packageName);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CyberdeckCard(
                  color: allowed ? DeckPalette.cyan.withValues(alpha: 0.45) : DeckPalette.softWhite,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  radius: 16,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(app.appName, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(
                              app.packageName,
                              style: const TextStyle(fontSize: 11, color: DeckPalette.mutedInk),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: allowed,
                        activeThumbColor: DeckPalette.ink,
                        onChanged: (v) async {
                          await bridge.togglePackage(app.packageName, v);
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStudioTab() {
    return ListView(
      physics: _drawingOnCanvas
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
      children: [
        // Notes card
        CyberdeckCard(
          color: DeckPalette.ochre,
          showBrackets: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('// QUICK NOTE → WATCH', style: TextStyle(fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              TextField(
                controller: _noteCtrl,
                maxLength: 180,
                maxLines: 2,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: DeckPalette.softWhite,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: DeckPalette.ink, width: 2),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: DeckPalette.ink, width: 2.4),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              CyberButton(
                compact: true,
                label: 'SEND NOTE',
                icon: Icons.send,
                color: DeckPalette.softWhite,
                onPressed: ble.connected ? () => ble.setNote(_noteCtrl.text) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 64x32 Pixel Art Badge Studio
        CyberdeckCard(
          color: DeckPalette.softWhite,
          showBrackets: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('// PX.64×32 STUDIO', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                  CyberButton(
                    compact: true,
                    label: '${_brushSize}PX',
                    color: DeckPalette.cyan,
                    onPressed: () => setState(() => _brushSize = (_brushSize % 3) + 1),
                  ),
                  const SizedBox(width: 6),
                  CyberButton(
                    compact: true,
                    label: _eraseMode ? 'ERASE' : 'DRAW',
                    icon: _eraseMode ? Icons.auto_fix_normal : Icons.edit,
                    color: _eraseMode ? DeckPalette.peach : DeckPalette.sage,
                    onPressed: () => setState(() => _eraseMode = !_eraseMode),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AspectRatio(
                aspectRatio: 2.0,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    void handlePoint(Offset pos, {required bool start}) {
                      final x = (pos.dx / constraints.maxWidth * 64).floor().clamp(0, 63);
                      final y = (pos.dy / constraints.maxHeight * 32).floor().clamp(0, 31);
                      final radius = _eraseMode ? math.max(1, _brushSize) : (_brushSize - 1);
                      setState(() {
                        if (start || _lastDrawX == null || _lastDrawY == null) {
                          _stampBrush(x, y, radius, !_eraseMode);
                        } else {
                          _drawLineOnArt(_lastDrawX!, _lastDrawY!, x, y, radius, !_eraseMode);
                        }
                        _lastDrawX = x;
                        _lastDrawY = y;
                      });
                    }

                    return Listener(
                      onPointerDown: (e) {
                        _pushArtHistory();
                        setState(() => _drawingOnCanvas = true);
                        handlePoint(e.localPosition, start: true);
                      },
                      onPointerMove: (e) {
                        if (_drawingOnCanvas) handlePoint(e.localPosition, start: false);
                      },
                      onPointerUp: (_) => setState(() {
                        _drawingOnCanvas = false;
                        _lastDrawX = null;
                        _lastDrawY = null;
                      }),
                      onPointerCancel: (_) => setState(() {
                        _drawingOnCanvas = false;
                        _lastDrawX = null;
                        _lastDrawY = null;
                      }),
                      child: Container(
                        decoration: BoxDecoration(
                          color: DeckPalette.ink,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DeckPalette.ink, width: 2),
                        ),
                        child: CustomPaint(painter: _PixelArtPainter(_artBytes)),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CyberButton(
                    compact: true,
                    label: 'UNDO',
                    icon: Icons.undo,
                    color: DeckPalette.softWhite,
                    onPressed: _artUndo.isNotEmpty ? _undoArt : null,
                  ),
                  CyberButton(
                    compact: true,
                    label: 'REDO',
                    icon: Icons.redo,
                    color: DeckPalette.softWhite,
                    onPressed: _artRedo.isNotEmpty ? _redoArt : null,
                  ),
                  CyberButton(
                    compact: true,
                    label: 'SMILEY',
                    color: DeckPalette.cyan,
                    onPressed: () {
                      _pushArtHistory();
                      setState(() => _seedDefaultArt(0));
                    },
                  ),
                  CyberButton(
                    compact: true,
                    label: 'HEART',
                    color: DeckPalette.peach,
                    onPressed: () {
                      _pushArtHistory();
                      setState(() => _seedDefaultArt(1));
                    },
                  ),
                  CyberButton(
                    compact: true,
                    label: 'SKULL',
                    color: DeckPalette.ochre,
                    onPressed: () {
                      _pushArtHistory();
                      setState(() => _seedDefaultArt(2));
                    },
                  ),
                  CyberButton(
                    compact: true,
                    label: 'CLEAR',
                    color: DeckPalette.softWhite,
                    onPressed: () {
                      _pushArtHistory();
                      setState(() => _artBytes.fillRange(0, 256, 0));
                    },
                  ),
                  CyberButton(
                    compact: true,
                    label: 'PUSH BADGE',
                    icon: Icons.upload,
                    color: DeckPalette.sage,
                    onPressed: ble.connected ? () => ble.sendArt64x32(_artBytes) : null,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFacesTab() {
    final activeFace = ble.status?.watchface ?? 0;
    return _FacesGrid(
      faceNames: _faceNames,
      activeFace: activeFace,
      connected: ble.connected,
      isActive: _tab == 3,
      onSelect: (i) => ble.setWatchface(i),
    );
  }

  Widget _buildBottomNav() {
    const items = [
      (Icons.dashboard_rounded, 'Deck'),
      (Icons.notifications_rounded, 'Alerts'),
      (Icons.brush_rounded, 'Studio'),
      (Icons.watch_rounded, 'Faces'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: CyberdeckCard(
        color: DeckPalette.softWhite,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        radius: 24,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(items.length, (i) {
            final selected = _tab == i;
            return GestureDetector(
              onTap: () => setState(() => _tab = i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? DeckPalette.ochre : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: selected ? Border.all(color: DeckPalette.ink, width: 2) : null,
                ),
                child: Row(
                  children: [
                    Icon(items[i].$1, size: 20, color: DeckPalette.ink),
                    if (selected) ...[
                      const SizedBox(width: 6),
                      Text(
                        items[i].$2,
                        style: const TextStyle(fontWeight: FontWeight.w900, color: DeckPalette.ink),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _PixelArtPainter extends CustomPainter {
  final Uint8List bytes;
  _PixelArtPainter(this.bytes);

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / 64.0;
    final ch = size.height / 32.0;
    final onPaint = Paint()..color = DeckPalette.cyan;
    for (int p = 0; p < 4; p++) {
      for (int x = 0; x < 64; x++) {
        final col = bytes[p * 64 + x];
        for (int b = 0; b < 8; b++) {
          if ((col & (1 << b)) != 0) {
            final y = p * 8 + b;
            canvas.drawRect(Rect.fromLTWH(x * cw, y * ch, cw + 0.3, ch + 0.3), onPaint);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PixelArtPainter oldDelegate) => true;
}

class _FacesGrid extends StatefulWidget {
  final List<String> faceNames;
  final int activeFace;
  final bool connected;
  final bool isActive;
  final ValueChanged<int> onSelect;

  const _FacesGrid({
    required this.faceNames,
    required this.activeFace,
    required this.connected,
    required this.isActive,
    required this.onSelect,
  });

  @override
  State<_FacesGrid> createState() => _FacesGridState();
}

class _FacesGridState extends State<_FacesGrid> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  );

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant _FacesGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.isActive && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cardColors = [
      DeckPalette.sage,
      DeckPalette.cyan,
      DeckPalette.ochre,
      DeckPalette.peach,
    ];
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value * 60.0;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
          ),
          itemCount: widget.faceNames.length,
          itemBuilder: (_, i) {
            final selected = i == widget.activeFace;
            return CyberdeckCard(
              color: selected
                  ? DeckPalette.ochre
                  : cardColors[i % cardColors.length].withValues(alpha: 0.45),
              padding: const EdgeInsets.all(10),
              showBrackets: selected,
              onTap: widget.connected ? () => widget.onSelect(i) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 2.0,
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF0E141B),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: DeckPalette.ink, width: 2),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: CustomPaint(
                            painter: _WatchfacePreviewPainter(i, t),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          widget.faceNames[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                            color: DeckPalette.ink,
                          ),
                        ),
                      ),
                      if (selected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: DeckPalette.ink,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: DeckPalette.cyan,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _WatchfacePreviewPainter extends CustomPainter {
  final int face;
  final double t;
  _WatchfacePreviewPainter(this.face, this.t);

  void _drawText(
    Canvas canvas,
    String text,
    Offset offset,
    double fontSize, {
    Color color = DeckPalette.cyan,
    FontWeight weight = FontWeight.w800,
    double letterSpacing = 0.5,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontFamily: 'monospace',
          letterSpacing: letterSpacing,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  void _drawCenteredText(
    Canvas canvas,
    String text,
    double width,
    double y,
    double fontSize, {
    Color color = DeckPalette.cyan,
    FontWeight weight = FontWeight.w800,
    double letterSpacing = 0.5,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: weight,
          fontFamily: 'monospace',
          letterSpacing: letterSpacing,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((width - tp.width) / 2, y));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 128.0;
    final sy = size.height / 64.0;
    final stroke = Paint()
      ..color = DeckPalette.cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final fill = Paint()..color = DeckPalette.cyan;
    final dimFill = Paint()..color = DeckPalette.cyan.withValues(alpha: 0.45);

    final sec = (t.floor() % 60).toString().padLeft(2, '0');
    final colonVisible = ((t * 2).floor() % 2) == 0;
    final timeStr = colonVisible ? '12:45' : '12 45';

    switch (face) {
      case 0: // NORMAL
        _drawCenteredText(canvas, 'TUE 17 DEC', size.width, 3 * sy, 7.5 * sy);
        _drawText(canvas, timeStr, Offset(5 * sx, 21 * sy), 21 * sy, letterSpacing: 1.2);
        _drawText(canvas, sec, Offset(102 * sx, 28 * sy), 12 * sy);
        _drawText(canvas, '* LINK', Offset(4 * sx, 52 * sy), 7 * sy);
        _drawText(canvas, 'SLP1', Offset(96 * sx, 52 * sy), 7 * sy);
        break;

      case 1: // SCAN
        _drawText(canvas, sec, Offset(106 * sx, 3 * sy), 8 * sy);
        _drawCenteredText(canvas, '12:45', size.width, 15 * sy, 21 * sy, letterSpacing: 1.4);
        final phase = t % 2.4;
        final scanOffset = phase < 0.6 ? -math.sin(phase / 0.6 * math.pi) * 28.0 : 0.0;
        for (int i = 0; i < 6; i++) {
          final y = (46 + i * 3 + scanOffset) * sy;
          canvas.drawLine(Offset(0, y), Offset(size.width, y), stroke..strokeWidth = 1.0);
        }
        break;

      case 2: // ANALOG
        final c = Offset(32 * sx, 33 * sy);
        final r = 24 * sy;
        canvas.drawCircle(c, r, stroke);
        for (int a = 0; a < 12; a++) {
          final q = a * math.pi * 2 / 12;
          canvas.drawCircle(
            Offset(c.dx + math.cos(q) * (r - 3 * sy), c.dy + math.sin(q) * (r - 3 * sy)),
            1.0,
            fill,
          );
        }
        final secAngle = t * math.pi * 2 / 60 - math.pi / 2;
        canvas.drawLine(c, Offset(c.dx + 11 * sx, c.dy - 14 * sy), stroke);
        canvas.drawLine(c, Offset(c.dx + 8 * sx, c.dy + 6 * sy), stroke);
        canvas.drawLine(
          c,
          Offset(c.dx + math.cos(secAngle) * 20 * sx, c.dy + math.sin(secAngle) * 20 * sy),
          stroke..strokeWidth = 0.8,
        );
        _drawText(canvas, '12:45', Offset(66 * sx, 18 * sy), 14 * sy);
        _drawText(canvas, 'SEC $sec', Offset(70 * sx, 40 * sy), 8 * sy);
        break;

      case 3: // PIXEL
        _drawText(canvas, '12', Offset(4 * sx, 8 * sy), 44 * sy, letterSpacing: 0);
        _drawText(canvas, '45', Offset(72 * sx, 5 * sy), 24 * sy);
        _drawText(canvas, sec, Offset(72 * sx, 35 * sy), 24 * sy);
        break;

      case 4: // MINIMAL
        _drawCenteredText(canvas, '12:45', size.width, 20 * sy, 22 * sy, letterSpacing: 1.4);
        _drawText(canvas, sec, Offset(108 * sx, 51 * sy), 8 * sy);
        break;

      case 5: // DATA
        _drawText(canvas, 'ESP32-C3', Offset(3 * sx, 2 * sy), 7.5 * sy);
        canvas.drawRect(Rect.fromLTWH(109 * sx, 3 * sy, 14 * sx, 6 * sy), stroke..strokeWidth = 1.0);
        canvas.drawRect(Rect.fromLTWH(111 * sx, 4.5 * sy, 9 * sx, 3 * sy), fill);
        _drawText(canvas, 'TIME 12:45:$sec', Offset(3 * sx, 13 * sy), 7.5 * sy);
        _drawText(canvas, 'DATE 17/12/2026', Offset(3 * sx, 25 * sy), 7.5 * sy);
        _drawText(canvas, 'WTH 22C SUN', Offset(3 * sx, 37 * sy), 7.5 * sy);
        _drawText(canvas, 'PHONE 85%', Offset(3 * sx, 49 * sy), 7.5 * sy);
        break;

      case 6: // RAIN
        for (int x = 4; x < 126; x += 10) {
          final speed = 18.0 + (x % 5) * 6.0;
          final head = ((t * speed + x * 3) % 72) - 8;
          final len = 14 + (x % 3) * 8;
          for (int dy = 0; dy < len; dy += 4) {
            final y = head - dy;
            if (y >= 0 && y < 62) {
              canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, 1.5 * sx, 2.2 * sy), dimFill);
            }
          }
        }
        _drawCenteredText(canvas, '12:45', size.width, 22 * sy, 18 * sy, letterSpacing: 1.5);
        break;

      case 7: // MATRIX
        const chars = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
        const laneX = [2, 14, 28, 44, 60, 76, 92, 108, 120];
        const laneSpeed = [22.0, 34.0, 26.0, 40.0, 29.0, 37.0, 24.0, 31.0, 36.0];
        for (int lane = 0; lane < laneX.length; lane++) {
          final head = ((t * laneSpeed[lane] + lane * 13) % 88) - 8;
          for (int n = 0; n < 4; n++) {
            final y = head - n * 9;
            if (y >= -6 && y < 64) {
              final ch = chars[(lane * 7 + n * 5 + (t * 6).floor()) % chars.length];
              _drawText(
                canvas,
                ch,
                Offset(laneX[lane] * sx, y * sy),
                7.2 * sy,
                color: n == 0 ? DeckPalette.cyan : DeckPalette.sage.withValues(alpha: 0.75),
              );
            }
          }
        }
        _drawText(canvas, '12:45', Offset(5 * sx, 21 * sy), 21 * sy, letterSpacing: 1.2);
        _drawText(canvas, sec, Offset(102 * sx, 28 * sy), 12 * sy);
        break;

      case 8: // CLOCK
        final c = Offset(64 * sx, 32 * sy);
        final r = 28 * sy;
        canvas.drawCircle(c, r, stroke);
        _drawText(canvas, '12', Offset(58 * sx, 5 * sy), 7 * sy);
        _drawText(canvas, '3', Offset(84 * sx, 28 * sy), 7 * sy);
        _drawText(canvas, '6', Offset(61 * sx, 51 * sy), 7 * sy);
        _drawText(canvas, '9', Offset(38 * sx, 28 * sy), 7 * sy);
        final secAngle = t * math.pi * 2 / 60 - math.pi / 2;
        canvas.drawLine(c, Offset(c.dx + 9 * sx, c.dy - 9 * sy), stroke);
        canvas.drawLine(c, Offset(c.dx - 15 * sx, c.dy - 8 * sy), stroke);
        canvas.drawLine(
          c,
          Offset(c.dx + math.cos(secAngle) * 23 * sx, c.dy + math.sin(secAngle) * 23 * sy),
          stroke..strokeWidth = 0.9,
        );
        break;

      case 9: // BIGTIME
        _drawCenteredText(canvas, timeStr, size.width, 16 * sy, 29 * sy, letterSpacing: 1.0);
        break;

      case 10: // CUBE
        final ax = t * 0.85;
        final ay = t * 1.05;
        final az = t * 0.65;
        final cax = math.cos(ax), sax = math.sin(ax);
        final cay = math.cos(ay), say = math.sin(ay);
        final caz = math.cos(az), saz = math.sin(az);
        final pts = <Offset>[];
        for (int i = 0; i < 8; i++) {
          final x = (i & 1) != 0 ? 1.0 : -1.0;
          final y = (i & 2) != 0 ? 1.0 : -1.0;
          final z = (i & 4) != 0 ? 1.0 : -1.0;
          final y1 = y * cax - z * sax;
          final z1 = y * sax + z * cax;
          final x2 = x * cay + z1 * say;
          final z2 = -x * say + z1 * cay;
          final x3 = x2 * caz - y1 * saz;
          final y3 = x2 * saz + y1 * caz;
          final scale = 58.0 / (z2 + 4.2);
          pts.add(Offset((32.0 + x3 * scale) * sx, (32.0 + y3 * scale) * sy));
        }
        for (int i = 0; i < 8; i++) {
          for (int bit = 0; bit < 3; bit++) {
            final j = i ^ (1 << bit);
            if (i < j) {
              canvas.drawLine(pts[i], pts[j], stroke..strokeWidth = 1.1);
            }
          }
        }
        _drawText(canvas, '12', Offset(78 * sx, 4 * sy), 24 * sy);
        _drawText(canvas, '45', Offset(78 * sx, 34 * sy), 24 * sy);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _WatchfacePreviewPainter oldDelegate) =>
      oldDelegate.face != face || oldDelegate.t != t;
}
