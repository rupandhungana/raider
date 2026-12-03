import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/logic/geo.dart';
import '../../domain/models/place.dart';

class PlaceSearchException implements Exception {
  const PlaceSearchException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Place search on OpenStreetMap through Photon, which knows Nepal's temples,
/// chowks and villages that commercial indexes miss.
class PlaceSearchService {
  PlaceSearchService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _host = 'photon.komoot.io';

  // Place pages vary what they send by browser; ask as Safari on iPhone.
  static const _userAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
      '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

  Future<List<Map<String, Object?>>> _photon(String path, Map<String, String> params) async {
    final http.Response response;
    try {
      response = await _client.get(Uri.https(_host, path, params)).timeout(const Duration(seconds: 15));
    } on Exception {
      throw const PlaceSearchException('No internet connection.');
    }
    if (response.statusCode != 200) throw PlaceSearchException('Place search failed (${response.statusCode}).');
    final body = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, Object?>;
    return ((body['features'] as List<Object?>?) ?? const []).cast<Map<String, Object?>>();
  }

  /// Places matching [text], nearest first when [near] is known.
  Future<List<Place>> search(String text, {LatLng? near}) async {
    final features = await _photon('/api/', {
      'q': text,
      'limit': '20',
      'lang': 'en',
      if (near != null) 'lat': '${near.latitude}',
      if (near != null) 'lon': '${near.longitude}',
    });
    final places = <Place>[];
    for (final feature in features) {
      final props = (feature['properties'] as Map<String, Object?>?) ?? const {};
      final name = (props['name'] as String?) ?? _street(props);
      if (name.isEmpty) continue;
      final coordinates = ((feature['geometry'] as Map<String, Object?>)['coordinates'] as List<Object?>).cast<num>();
      final point = LatLng(coordinates[1].toDouble(), coordinates[0].toDouble());
      final duplicate = places.any((p) => p.name.toLowerCase() == name.toLowerCase() && haversine(p.point, point) < 250);
      if (duplicate) continue;
      places.add(
        Place(
          id: 'osm:${props['osm_type'] ?? ''}${props['osm_id'] ?? '${point.latitude},${point.longitude}'}',
          name: name,
          address: _address(props, name),
          point: point,
          distanceKm: near == null ? null : haversine(near, point) / 1000,
        ),
      );
    }
    return places;
  }

  /// A name and address for a dropped pin, or null when nothing is known there.
  Future<({String name, String address})?> reverse(LatLng point) async {
    final features = await _photon('/reverse', {
      'lat': '${point.latitude}',
      'lon': '${point.longitude}',
      'lang': 'en',
      'limit': '1',
    });
    if (features.isEmpty) return null;
    final props = (features.first['properties'] as Map<String, Object?>?) ?? const {};
    final name = (props['name'] as String?) ?? _street(props);
    final address = _address(props, name);
    if (name.isEmpty && address.isEmpty) return null;
    return (name: name.isEmpty ? address.split(',').first : name, address: address);
  }

  /// Opens a shared maps link for map_links to read. Redirects are followed by
  /// hand, since short links say where they lead only in the redirect itself.
  Future<({String url, String html})?> load(String link) async {
    try {
      var url = Uri.parse(link);
      for (var hop = 0; hop < 6; hop++) {
        final request = http.Request('GET', url)
          ..followRedirects = false
          ..headers['User-Agent'] = _userAgent;
        final response = await http.Response.fromStream(
          await _client.send(request).timeout(const Duration(seconds: 15)),
        );
        final location = response.headers['location'];
        if (response.statusCode >= 300 && response.statusCode < 400 && location != null) {
          url = url.resolve(location);
          continue;
        }
        final html = response.statusCode == 200 ? response.body : '';
        return (url: url.toString(), html: html.length > 500000 ? html.substring(0, 500000) : html);
      }
      return (url: url.toString(), html: '');
    } on Exception {
      return null;
    }
  }

  static String _street(Map<String, Object?> p) =>
      [p['street'], p['housenumber']].whereType<String>().where((s) => s.isNotEmpty).join(' ');

  /// "Kathmandu, Bagmati Province, Nepal", skipping parts that repeat the name.
  static String _address(Map<String, Object?> p, String name) {
    final parts = <String>[];
    for (final part in [_street(p), p['district'], p['city'] ?? p['county'], p['state'], p['country']]) {
      if (part is String && part.isNotEmpty && part != name && !parts.contains(part)) parts.add(part);
    }
    return parts.join(', ');
  }
}
