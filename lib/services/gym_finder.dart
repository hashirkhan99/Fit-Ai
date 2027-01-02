import 'dart:async';
import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'dart:math' as math;
import 'package:url_launcher/url_launcher.dart';
import '../config/ai_config.dart';

class Gym {
  const Gym({
    required this.name,
    required this.lat,
    required this.lon,
    required this.distanceM,
    this.address = '',
    this.hours = '',
    this.phone = '',
    this.website = '',
    this.rating = 0,
    this.mapsUrl = '',
  });

  final String name;
  final double lat;
  final double lon;
  final double distanceM;
  final String address;
  final String hours;
  final String phone;
  final String website;
  final double rating; // Google rating, 0 when unknown
  final String mapsUrl; // Google Maps page of this place, when known

  String get distanceText => distanceM < 1000
      ? '${distanceM.round()} m'
      : '${(distanceM / 1000).toStringAsFixed(distanceM < 10000 ? 1 : 0)} km';
}

class GymSearchResult {
  const GymSearchResult(this.lat, this.lon, this.gyms, this.radiusKm, {this.fromGoogle = false});
  final double lat;
  final double lon;
  final List<Gym> gyms;
  final int radiusKm;
  final bool fromGoogle;
}

/// A place on the map. [approximate] is true for a city-level guess.
class GeoPoint {
  const GeoPoint(this.latitude, this.longitude, {this.approximate = false});
  final double latitude;
  final double longitude;
  final bool approximate;
}

/// A problem the user can fix (location off, permission refused).
class LocationProblem implements Exception {
  const LocationProblem(this.message, {this.openSettings = false, this.openLocation = false});
  final String message;
  final bool openSettings; // permission permanently refused: open app settings
  final bool openLocation; // GPS switched off: open location settings
  @override
  String toString() => message;
}

/// Finds gyms around the user with OpenStreetMap (free, no API key),
/// and opens Google Maps for directions.
class GymFinder {
  // overpass-api.de bans the default "Dart" user agent, so every request
  // names the app. Dead mirrors (kumi.systems) are removed.
  static const _servers = [
    'https://overpass-api.de/api/interpreter',
    'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];
  static const _headers = {
    'User-Agent': 'FitaiApp/1.0 (Flutter fitness app; gyms near me)',
    'Accept': 'application/json',
  };

  static Future<GeoPoint> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationProblem('Your location is switched off. Turn it on to find gyms near you.',
          openLocation: true);
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied) {
      throw const LocationProblem('Fitai needs your location to find gyms near you.');
    }
    if (perm == LocationPermission.deniedForever) {
      throw const LocationProblem(
          'Location permission is blocked. Allow it in the app settings to find gyms near you.',
          openSettings: true);
    }

    // 1. A recent fix (last 30 min) from either provider: instant.
    Position? last;
    for (final lm in const [false, true]) {
      try {
        final p = await Geolocator.getLastKnownPosition(forceAndroidLocationManager: lm);
        if (p != null && (last == null || p.timestamp.isAfter(last.timestamp))) last = p;
      } catch (_) {}
    }
    if (last != null && DateTime.now().difference(last.timestamp).inMinutes < 30) {
      return GeoPoint(last.latitude, last.longitude);
    }

    // 2. Ask Google's fused provider AND Android's own GPS/network provider
    // at the same time; the first answer wins. Phones differ: on some only
    // the fused one gives a fix indoors, on others it shows a dialog and
    // fails when the user taps "No thanks".
    final fresh = await _firstFix(const Duration(seconds: 15));
    if (fresh != null) return GeoPoint(fresh.latitude, fresh.longitude);
    if (last != null) return GeoPoint(last.latitude, last.longitude);

    // 3. Rough city-level position from the internet connection.
    final ip = await _ipLocation();
    if (ip != null) return ip;
    throw const LocationProblem(
        'Could not get your location. Please try again outside or near a window, '
        'or open Google Maps below.');
  }

  static Future<Position?> _firstFix(Duration limit) async {
    final done = Completer<Position?>();
    var failed = 0;
    final tries = <Future<Position>>[
      Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(accuracy: LocationAccuracy.low, timeLimit: limit)),
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        Geolocator.getCurrentPosition(
            locationSettings: AndroidSettings(
                accuracy: LocationAccuracy.low, forceLocationManager: true, timeLimit: limit)),
    ];
    for (final t in tries) {
      t.then((p) {
        if (!done.isCompleted) done.complete(p);
      }).catchError((Object _) {
        failed++;
        if (failed == tries.length && !done.isCompleted) done.complete(null);
      });
    }
    return done.future.timeout(limit + const Duration(seconds: 3), onTimeout: () => null);
  }

  /// City-level position from the IP address (two free services).
  static Future<GeoPoint?> _ipLocation() async {
    const sources = [
      ['https://ipwho.is/', 'latitude', 'longitude'],
      ['https://ipapi.co/json/', 'latitude', 'longitude'],
    ];
    for (final s in sources) {
      try {
        final res = await http.get(Uri.parse(s[0]), headers: _headers).timeout(const Duration(seconds: 8));
        if (res.statusCode != 200) continue;
        final d = jsonDecode(utf8.decode(res.bodyBytes));
        final la = d is Map ? d[s[1]] : null, lo = d is Map ? d[s[2]] : null;
        if (la is num && lo is num && (la != 0 || lo != 0)) {
          return GeoPoint(la.toDouble(), lo.toDouble(), approximate: true);
        }
      } catch (_) {}
    }
    return null;
  }

  /// Gyms around [lat],[lon], nearest first. Uses Google Places when a key
  /// is set, otherwise free OpenStreetMap data (map tags + name search),
  /// widening from 10 km to 25 km when nothing is close.
  static Future<GymSearchResult> nearbyAt(double lat, double lon) async {
    if (kGooglePlacesApiKey.isNotEmpty) {
      try {
        final g = await _googlePlaces(lat, lon, 15000);
        if (g.isNotEmpty) return GymSearchResult(lat, lon, g, 15, fromGoogle: true);
      } catch (_) {/* fall back to open data */}
    }
    final near = await _openData(lat, lon, 10000);
    if (near.isNotEmpty) return GymSearchResult(lat, lon, near, 10);
    try {
      return GymSearchResult(lat, lon, await _openData(lat, lon, 25000), 25);
    } catch (_) {
      return GymSearchResult(lat, lon, near, 10); // the wider search failed: keep the answer we have
    }
  }

  /// Map tags (Overpass) and name search (Nominatim) together. Fails only
  /// when both sources fail.
  static Future<List<Gym>> _openData(double lat, double lon, int radiusM) async {
    List<Gym>? tagged, named;
    Object? err;
    await Future.wait([
      search(lat, lon, radiusM).then((g) => tagged = g).catchError((Object e) {
        err = e;
        return <Gym>[];
      }),
      _nominatim(lat, lon, radiusM).then((g) => named = g).catchError((Object e) => <Gym>[]),
    ]);
    if (tagged == null && (named == null || named!.isEmpty)) throw err ?? Exception('No map data');
    final out = <Gym>[...?tagged];
    for (final g in named ?? const <Gym>[]) {
      final dup = out.any((o) =>
          Geolocator.distanceBetween(o.lat, o.lon, g.lat, g.lon) < 120 ||
          (o.name.toLowerCase() == g.name.toLowerCase() &&
              Geolocator.distanceBetween(o.lat, o.lon, g.lat, g.lon) < 600));
      if (!dup) out.add(g);
    }
    out.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return out;
  }

  /// Nominatim free-text search: finds places whose NAME says gym/fitness
  /// even when the map has no gym tag on them.
  static Future<List<Gym>> _nominatim(double lat, double lon, int radiusM) async {
    final dLat = radiusM / 111000;
    final dLon = radiusM / (111000 * math.cos(lat * math.pi / 180).abs().clamp(0.2, 1));
    final out = <Gym>[];
    for (final q in const ['gym', 'fitness']) {
      final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
        'q': q,
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '40',
        'bounded': '1',
        'viewbox': '${lon - dLon},${lat + dLat},${lon + dLon},${lat - dLat}',
      });
      final res = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) continue;
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data is! List) continue;
      for (final e in data.whereType<Map>()) {
        final la = double.tryParse('${e['lat']}'), lo = double.tryParse('${e['lon']}');
        if (la == null || lo == null) continue;
        final name = '${e['name'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final d = Geolocator.distanceBetween(lat, lon, la, lo);
        if (d > radiusM) continue;
        final a = e['address'] is Map ? e['address'] as Map : const {};
        final address = [a['road'], a['suburb'] ?? a['neighbourhood'], a['city'] ?? a['town']]
            .where((x) => x != null && '$x'.trim().isNotEmpty)
            .join(', ');
        if (out.any((o) => o.name == name && (o.lat - la).abs() < 0.001)) continue;
        out.add(Gym(name: name, lat: la, lon: lo, distanceM: d, address: address));
      }
      // Nominatim asks for at most one request per second.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    }
    return out;
  }

  /// Google Places (New) nearby search: Google's own gym list.
  static Future<List<Gym>> _googlePlaces(double lat, double lon, int radiusM) async {
    final res = await http
        .post(
          Uri.parse('https://places.googleapis.com/v1/places:searchNearby'),
          headers: {
            'Content-Type': 'application/json',
            'X-Goog-Api-Key': kGooglePlacesApiKey,
            'X-Goog-FieldMask': 'places.displayName,places.location,places.shortFormattedAddress,'
                'places.rating,places.nationalPhoneNumber,places.websiteUri,places.googleMapsUri',
          },
          body: jsonEncode({
            'includedTypes': ['gym', 'fitness_center'],
            'maxResultCount': 20,
            'rankPreference': 'DISTANCE',
            'locationRestriction': {
              'circle': {
                'center': {'latitude': lat, 'longitude': lon},
                'radius': radiusM.toDouble(),
              }
            },
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) throw 'Places HTTP ${res.statusCode}';
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    final places = data is Map && data['places'] is List ? data['places'] as List : const [];
    final out = <Gym>[];
    for (final p in places.whereType<Map>()) {
      final loc = p['location'];
      if (loc is! Map || loc['latitude'] is! num || loc['longitude'] is! num) continue;
      final la = (loc['latitude'] as num).toDouble(), lo = (loc['longitude'] as num).toDouble();
      final name = p['displayName'] is Map ? '${(p['displayName'] as Map)['text'] ?? ''}' : '';
      out.add(Gym(
        name: name.isEmpty ? 'Gym' : name,
        lat: la,
        lon: lo,
        distanceM: Geolocator.distanceBetween(lat, lon, la, lo),
        address: '${p['shortFormattedAddress'] ?? ''}',
        phone: '${p['nationalPhoneNumber'] ?? ''}',
        website: '${p['websiteUri'] ?? ''}',
        rating: (p['rating'] is num) ? (p['rating'] as num).toDouble() : 0,
        mapsUrl: '${p['googleMapsUri'] ?? ''}',
      ));
    }
    out.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return out;
  }

  /// Asks all map servers at once and uses the first good answer, so one
  /// slow, busy or blocked server no longer breaks the search.
  static Future<List<Gym>> search(double lat, double lon, int radiusM) async {
    final around = '(around:$radiusM,$lat,$lon)';
    final query = '[out:json][timeout:25];('
        'nwr["leisure"="fitness_centre"]$around;'
        'nwr["sport"="fitness"]$around;'
        'nwr["amenity"="gym"]$around;'
        'nwr["leisure"="sports_centre"]["sport"~"fitness|bodybuilding|weightlifting|crossfit"]$around;'
        ');out center tags 80;';

    final done = Completer<List<Gym>>();
    final errors = <String>[];
    for (final server in _servers) {
      _ask(server, query).then((data) {
        if (!done.isCompleted) done.complete(_parse(data, lat, lon));
      }).catchError((Object e) {
        errors.add('$e');
        if (errors.length == _servers.length && !done.isCompleted) {
          done.completeError(Exception('Could not load gyms right now. Check your internet, '
              'or use "Open in Google Maps" instead.'));
        }
      });
    }
    return done.future;
  }

  /// One server. Throws unless the reply is real map data: a busy or
  /// blocked server often answers 200 with an error message instead.
  static Future<Map<String, dynamic>> _ask(String server, String query) async {
    final res = await http
        .post(Uri.parse(server), headers: _headers, body: {'data': query})
        .timeout(const Duration(seconds: 35));
    if (res.statusCode != 200) throw 'HTTP ${res.statusCode}';
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is! Map<String, dynamic> || data['elements'] is! List) {
      throw 'bad reply: ${data is Map ? (data['error'] ?? data['remark']) : 'not JSON'}';
    }
    final remark = '${data['remark'] ?? ''}';
    if (remark.contains('runtime error') || remark.contains('timed out')) throw remark;
    return data;
  }

  static List<Gym> _parse(dynamic data, double lat, double lon) {
    final out = <Gym>[];
    final seen = <String>{};
    final elements = data is Map ? data['elements'] : null;
    if (elements is! List) return out;
    for (final e in elements.whereType<Map>()) {
      final center = e['center'] is Map ? e['center'] as Map : e;
      final la = center['lat'], lo = center['lon'];
      if (la is! num || lo is! num) continue;
      final tags = e['tags'] is Map ? Map<String, dynamic>.from(e['tags'] as Map) : <String, dynamic>{};
      final name = (tags['name:en'] ?? tags['name'] ?? '').toString().trim();
      final key = '${name.toLowerCase()}|${la.toStringAsFixed(3)}|${lo.toStringAsFixed(3)}';
      if (!seen.add(key)) continue;
      final address = [
        tags['addr:housenumber'],
        tags['addr:street'],
        tags['addr:suburb'] ?? tags['addr:district'],
        tags['addr:city'],
      ].where((x) => x != null && '$x'.trim().isNotEmpty).join(', ');
      out.add(Gym(
        name: name.isEmpty ? 'Gym / fitness centre' : name,
        lat: la.toDouble(),
        lon: lo.toDouble(),
        distanceM: Geolocator.distanceBetween(lat, lon, la.toDouble(), lo.toDouble()),
        address: address,
        hours: (tags['opening_hours'] ?? '').toString(),
        phone: (tags['phone'] ?? tags['contact:phone'] ?? '').toString(),
        website: (tags['website'] ?? tags['contact:website'] ?? '').toString(),
      ));
    }
    out.sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return out;
  }

  // ---------------- Open in other apps ----------------

  static Future<bool> directions(Gym g) => _open(Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${g.lat},${g.lon}&travelmode=driving'));

  /// Opens Google Maps searching for gyms around the user. On Android the
  /// geo: link opens the Maps app straight into a "gym" search at that
  /// spot; the web link is the fallback (and the iPhone path).
  static Future<bool> searchInMaps(double? lat, double? lon) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final geo = lat == null
          ? Uri.parse('geo:0,0?q=${Uri.encodeComponent('gym near me')}')
          : Uri.parse('geo:$lat,$lon?q=${Uri.encodeComponent('gym')}&z=14');
      if (await _open(geo)) return true;
    }
    final q = lat == null ? 'gym near me' : 'gym near $lat,$lon';
    return _open(Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': q}));
  }

  static Future<bool> call(Gym g) => _open(Uri(scheme: 'tel', path: g.phone.replaceAll(' ', '')));

  static Future<bool> website(Gym g) =>
      _open(Uri.parse(g.website.startsWith('http') ? g.website : 'https://${g.website}'));

  static Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();
  static Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
