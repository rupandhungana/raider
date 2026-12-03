import 'dart:convert';

import 'package:latlong2/latlong.dart';

/// Turns a place pasted from another maps app into a destination: Apple Maps
/// and Google Maps links (including short links and place pages), geo: URIs,
/// or plain "lat, lon" text. Ported from the Expo app.
sealed class SharedPlace {
  const SharedPlace();
}

/// An exact point, with a name when the link carried one.
class SharedPoint extends SharedPlace {
  const SharedPoint(this.point, [this.name]);

  final LatLng point;
  final String? name;
}

/// Only a name or address, to look up with place search.
class SharedQuery extends SharedPlace {
  const SharedQuery(this.query);

  final String query;
}

/// Opens a link, following redirects, and returns where it landed and the page it served.
typedef LinkLoader = Future<({String url, String html})?> Function(String link);

final _coords = RegExp(r'(-?\d{1,2}(?:\.\d+)?)\s*,\s*(-?\d{1,3}(?:\.\d+)?)');
final _link = RegExp(r'''https?://[^\s<>"']+''', caseSensitive: false);

/// True when the text looks like something [resolveSharedPlace] can read.
bool looksLikeSharedPlace(String text) =>
    RegExp(r'https?://|geo:', caseSensitive: false).hasMatch(text) || _coords.hasMatch(text.trim());

LatLng? _point(String? text) {
  final match = text == null ? null : _coords.firstMatch(text);
  if (match == null) return null;
  final lat = double.tryParse(match[1]!), lon = double.tryParse(match[2]!);
  if (lat == null || lon == null || (lat == 0 && lon == 0) || lat.abs() > 90 || lon.abs() > 180) return null;
  return LatLng(lat, lon);
}

String _decode(String text) {
  try {
    return Uri.decodeComponent(text.replaceAll('+', ' '));
  } catch (_) {
    return text;
  }
}

/// Google's `geocode` parameter holds one base64 protobuf per stop
/// ("start;destination"). In each, fields 2 and 3 are the stop's latitude and
/// longitude as fixed32 millionths of a degree.
LatLng? _geocodePoint(String? value) {
  final stops = value?.split(';').where((s) => s.isNotEmpty).toList() ?? const [];
  if (stops.isEmpty) return null;
  List<int> bytes;
  try {
    var clean = stops.last.replaceAll(' ', '+').replaceAll('-', '+').replaceAll('_', '/').replaceAll('=', '');
    clean = clean.padRight((clean.length + 3) ~/ 4 * 4, '=');
    bytes = base64.decode(clean);
  } catch (_) {
    return null;
  }
  double? lat, lon;
  var i = 0;
  while (i < bytes.length) {
    final tag = bytes[i++];
    final field = tag >> 3, wire = tag & 7;
    if (wire == 5) {
      if (i + 4 > bytes.length) break;
      var raw = bytes[i] | (bytes[i + 1] << 8) | (bytes[i + 2] << 16) | (bytes[i + 3] << 24);
      if (raw >= 0x80000000) raw -= 0x100000000;
      i += 4;
      if (field == 2) lat = raw / 1e6;
      if (field == 3) lon = raw / 1e6;
    } else if (wire == 1) {
      i += 8;
    } else if (wire == 0) {
      while (i < bytes.length && bytes[i++] & 0x80 != 0) {}
    } else if (wire == 2) {
      var length = 0, shift = 0, byte = 0;
      do {
        byte = i < bytes.length ? bytes[i++] : 0;
        length |= (byte & 0x7f) << shift;
        shift += 7;
      } while (byte & 0x80 != 0 && i < bytes.length);
      i += length;
    } else {
      break;
    }
  }
  return lat != null && lon != null ? _point('$lat,$lon') : null;
}

/// Reads a destination out of a link's address alone, without opening it.
SharedPlace? _fromUrl(String raw) {
  final Uri url;
  try {
    url = Uri.parse(raw);
  } catch (_) {
    return null;
  }
  final host = url.host.toLowerCase().replaceFirst(RegExp(r'^www\.'), '');
  String? read(String name) {
    final value = url.queryParameters[name];
    return value == null || value.isEmpty ? null : value;
  }

  // Google's consent page wraps the real link.
  final wrapped = read('continue');
  if (host.startsWith('consent.') && wrapped != null) return _fromUrl(wrapped);

  if (host.contains('apple')) {
    final name = read('name') ?? read('q');
    final at = _point(read('coordinate')) ?? _point(read('ll')) ?? _point(read('daddr')) ?? _point(read('sll'));
    if (at != null) return SharedPoint(at, name != null && !_coords.hasMatch(name) ? name : null);
    final text = read('address') ?? read('daddr') ?? read('q') ?? read('name');
    return text == null ? null : SharedQuery(text);
  }

  if (host.contains('google') || host.contains('goo.gl')) {
    final path = _decode(url.path);
    // A place page carries its exact pin as !3d<lat>!4d<lon>; "@lat,lon" is only the camera.
    final pin = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)').firstMatch(raw);
    final place = RegExp(r'/place/([^/@]+)').firstMatch(path)?[1];
    if (pin != null) return SharedPoint(LatLng(double.parse(pin[1]!), double.parse(pin[2]!)), place);
    final at =
        _point(read('q')) ??
        _point(read('query')) ??
        _point(read('destination')) ??
        _point(read('daddr')) ??
        _point(read('ll'));
    if (at != null) return SharedPoint(at, place);
    final camera = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)').firstMatch(path);
    final cameraPoint = camera == null ? null : LatLng(double.parse(camera[1]!), double.parse(camera[2]!));
    if (place != null) return cameraPoint != null ? SharedPoint(cameraPoint, place) : SharedQuery(place);
    // A shared route: daddr is the destination, and Google packs each stop's exact point into `geocode`.
    final destination = read('daddr') ?? read('destination');
    if (destination != null) {
      final point = _geocodePoint(read('geocode'));
      final name = destination.split(',').first.trim();
      if (point != null) return SharedPoint(point, name.isEmpty ? null : name);
      return SharedQuery(destination);
    }
    final text = read('q') ?? read('query');
    if (text != null) return SharedQuery(text);
    return cameraPoint == null ? null : SharedPoint(cameraPoint);
  }

  final at = _point(_decode(raw));
  return at == null ? null : SharedPoint(at);
}

String? _entities(String? text) {
  final clean = text
      ?.replaceAll('&amp;', '&')
      .replaceAll(RegExp('&#39;|&apos;'), "'")
      .replaceAll('&quot;', '"')
      .trim();
  return clean == null || clean.isEmpty ? null : clean;
}

/// Reads a location from a place page: Apple's place:location meta tags, JSON, or map links in it.
SharedPoint? _scrape(String html) {
  String? meta(String property) => RegExp('$property"\\s+content="([^"]+)"').firstMatch(html)?[1];
  final name = _entities(meta('og:title'));
  final lat = double.tryParse(meta('place:location:latitude') ?? '');
  final lon = double.tryParse(meta('place:location:longitude') ?? '');
  if (lat != null && lon != null && (lat != 0 || lon != 0)) return SharedPoint(LatLng(lat, lon), name);
  for (final pattern in [
    r'"latitude"\s*:\s*(-?\d+(?:\.\d+)?)\s*,\s*"longitude"\s*:\s*(-?\d+(?:\.\d+)?)',
    r'(?:coordinate|ll)=(-?\d+(?:\.\d+)?)(?:,|%2C)(-?\d+(?:\.\d+)?)',
    r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)',
  ]) {
    final match = RegExp(pattern).firstMatch(html);
    if (match != null) return SharedPoint(LatLng(double.parse(match[1]!), double.parse(match[2]!)), name);
  }
  return null;
}

/// A destination from one link: from its address if possible, otherwise by opening it.
Future<SharedPlace?> _resolveLink(String link, LinkLoader load) async {
  final direct = _fromUrl(link);
  if (direct is SharedPoint) return direct;
  final page = await load(link);
  if (page == null) return direct;
  final landed = page.url != link ? _fromUrl(page.url) : null;
  if (landed is SharedPoint) return landed;
  return _scrape(page.html) ?? landed ?? direct;
}

SharedPlace? _fromGeo(String text) {
  final geo = RegExp(r'geo:([^\n]+)', caseSensitive: false).firstMatch(text)?[1]?.trim();
  if (geo == null) return null;
  final parts = geo.split('?');
  final pair = parts.length > 1
      ? parts[1].split('&').map((p) => p.split('=')).where((kv) => kv.first == 'q' && kv.length > 1).firstOrNull
      : null;
  final label = pair?[1];
  final name = label == null ? null : _decode(label).replaceAll(RegExp(r'^[\d.,\-\s]+\(|\)$'), '');
  final at = _point(parts.first);
  if (at != null) return SharedPoint(at, name == null || name.isEmpty ? null : name);
  return name == null || name.isEmpty ? null : SharedQuery(name);
}

/// The destination in whatever was pasted. Tries every link (the first with a
/// real point wins), then geo: URIs and coordinates, then falls back to a place name.
Future<SharedPlace?> resolveSharedPlace(String text, LinkLoader load) async {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;

  final geo = _fromGeo(trimmed);
  if (geo is SharedPoint) return geo;

  final links = _link.allMatches(trimmed).map((m) => m[0]!).toList();
  var fallback = geo;
  for (final link in links) {
    final place = await _resolveLink(link, load);
    if (place is SharedPoint) return place;
    fallback ??= place;
  }

  final rest = links.fold(trimmed, (s, link) => s.replaceAll(link, ' ')).trim();
  final at = _point(rest);
  if (at != null) return SharedPoint(at);
  if (fallback != null) return fallback;
  final words = rest.split('\n').first.trim();
  return words.isEmpty ? null : SharedQuery(words);
}
