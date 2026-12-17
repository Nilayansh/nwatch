import 'dart:convert';
import 'dart:io';

class LiveWeather {
  final String resolvedName;
  final int tempC;
  final int condCode; // 1=SUN, 2=CLOUD, 3=RAIN, 4=STORM, 5=SNOW
  final String condLabel;

  const LiveWeather({
    required this.resolvedName,
    required this.tempC,
    required this.condCode,
    required this.condLabel,
  });
}

class WeatherService {
  static Future<LiveWeather?> fetchByCity(String city) async {
    final q = city.trim();
    if (q.isEmpty) return null;

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
        'name': q,
        'count': '1',
        'language': 'en',
        'format': 'json',
      });
      final geoReq = await client.getUrl(geoUri);
      final geoRes = await geoReq.close();
      if (geoRes.statusCode != 200) return null;
      final geoJson = jsonDecode(await utf8.decodeStream(geoRes)) as Map<String, dynamic>;
      final results = geoJson['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) return null;

      final first = results.first as Map<String, dynamic>;
      final lat = (first['latitude'] as num).toDouble();
      final lon = (first['longitude'] as num).toDouble();
      final name = first['name']?.toString() ?? q;
      return fetchByCoords(lat, lon, label: name);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<LiveWeather?> fetchByCoords(double lat, double lon, {String label = 'GPS'}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final wxUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': lat.toStringAsFixed(4),
        'longitude': lon.toStringAsFixed(4),
        'current': 'temperature_2m,weather_code',
      });
      final wxReq = await client.getUrl(wxUri);
      final wxRes = await wxReq.close();
      if (wxRes.statusCode != 200) return null;
      final wxJson = jsonDecode(await utf8.decodeStream(wxRes)) as Map<String, dynamic>;
      final current = wxJson['current'] as Map<String, dynamic>?;
      if (current == null) return null;

      final temp = (current['temperature_2m'] as num).round();
      final wmo = (current['weather_code'] as num).toInt();

      final (code, condLabel) = _mapWmo(wmo);
      return LiveWeather(
        resolvedName: label,
        tempC: temp,
        condCode: code,
        condLabel: condLabel,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static (int, String) _mapWmo(int wmo) {
    if (wmo <= 1) return (1, 'SUN');
    if (wmo <= 3 || wmo == 45 || wmo == 48) return (2, 'CLOUD');
    if ((wmo >= 71 && wmo <= 77) || wmo == 85 || wmo == 86) return (5, 'SNOW');
    if (wmo >= 95) return (4, 'STORM');
    return (3, 'RAIN');
  }
}
