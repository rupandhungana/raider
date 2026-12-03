import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/logic/geo.dart';
import '../../domain/models/nav_route.dart';

class RoutingException implements Exception {
  const RoutingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Motorcycle routing on OpenStreetMap, from the public Valhalla server. In
/// Nepal its road network follows every lane, where commercial maps join a few
/// far-apart points with straight lines through city blocks.
class RoutingService {
  RoutingService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static final _endpoint = Uri.parse('https://valhalla1.openstreetmap.de/route');

  /// The best route first, then up to two alternatives. [headingDeg] starts
  /// off in the direction the bike is already going, instead of a U-turn.
  Future<List<NavRoute>> routes(LatLng from, LatLng to, RouteStyle style, {double? headingDeg}) async {
    final start = <String, Object>{'lat': from.latitude, 'lon': from.longitude};
    if (headingDeg != null) {
      start['heading'] = ((headingDeg % 360) + 360).round() % 360;
      start['heading_tolerance'] = 60;
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'locations': [
                start,
                {'lat': to.latitude, 'lon': to.longitude},
              ],
              'costing': 'motorcycle',
              'alternates': 2,
              // Twisty roads keeps off highways, onto the smaller roads.
              'costing_options': {
                'motorcycle': style == RouteStyle.twisty
                    ? {'use_highways': 0, 'use_trails': 0.2}
                    : {'use_highways': 1},
              },
              'directions_options': {'units': 'kilometers', 'language': 'en-US'},
            }),
          )
          .timeout(const Duration(seconds: 20));
    } on Exception {
      throw const RoutingException('No internet connection.');
    }
    final body = jsonDecode(response.body) as Map<String, Object?>;
    final trip = body['trip'] as Map<String, Object?>?;
    if (response.statusCode != 200 || trip == null) {
      throw RoutingException(
        body['error'] is String ? 'No route: ${body['error']}.' : 'Routing failed (${response.statusCode}).',
      );
    }
    final alternates = (body['alternates'] as List<Object?>? ?? const [])
        .map((a) => (a as Map<String, Object?>)['trip'] as Map<String, Object?>);
    return [for (final t in [trip, ...alternates]) _route(t)];
  }

  static NavRoute _route(Map<String, Object?> trip) {
    final legs = (trip['legs'] as List<Object?>).cast<Map<String, Object?>>();
    final points = [for (final leg in legs) ...decodePolyline6(leg['shape'] as String)];
    if (points.length < 2) throw const RoutingException('The routing service returned no route.');
    final cumulative = cumulativeDistances(points);
    final last = points.length - 1;
    final maneuvers = (legs.first['maneuvers'] as List<Object?>).cast<Map<String, Object?>>();
    final summary = trip['summary'] as Map<String, Object?>;
    return NavRoute(
      points: points,
      durationS: (summary['time'] as num).toDouble(),
      instructions: [
        for (final m in maneuvers)
          () {
            final at = ((m['begin_shape_index'] as num).toInt()).clamp(0, last);
            final streets = (m['street_names'] as List<Object?>?)?.cast<String>();
            return Instruction(
              offsetM: cumulative[at],
              maneuver: _maneuvers[(m['type'] as num).toInt()] ?? Maneuver.straight,
              message: (m['instruction'] as String? ?? '').replaceFirst(RegExp(r'\.$'), ''),
              street: streets == null || streets.isEmpty ? null : streets.first,
              point: points[at],
            );
          }(),
      ],
    );
  }

  // Valhalla's maneuver types.
  static const _maneuvers = {
    1: Maneuver.depart,
    2: Maneuver.depart,
    3: Maneuver.depart,
    4: Maneuver.arrive,
    5: Maneuver.arrive,
    6: Maneuver.arrive,
    7: Maneuver.straight,
    8: Maneuver.straight,
    9: Maneuver.slightRight,
    10: Maneuver.right,
    11: Maneuver.sharpRight,
    12: Maneuver.uTurn,
    13: Maneuver.uTurn,
    14: Maneuver.sharpLeft,
    15: Maneuver.left,
    16: Maneuver.slightLeft,
    17: Maneuver.straight,
    18: Maneuver.slightRight,
    19: Maneuver.slightLeft,
    20: Maneuver.exitRight,
    21: Maneuver.exitLeft,
    22: Maneuver.straight,
    23: Maneuver.slightRight,
    24: Maneuver.slightLeft,
    25: Maneuver.merge,
    26: Maneuver.roundabout,
    27: Maneuver.roundabout,
    28: Maneuver.ferry,
    29: Maneuver.straight,
    37: Maneuver.merge,
    38: Maneuver.merge,
  };
}

/// Decodes Valhalla's encoded polyline (six decimal places).
List<LatLng> decodePolyline6(String encoded) {
  final points = <LatLng>[];
  var index = 0, lat = 0, lon = 0;
  while (index < encoded.length) {
    for (var axis = 0; axis < 2; axis++) {
      var result = 0, shift = 0, byte = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final delta = result & 1 != 0 ? ~(result >> 1) : result >> 1;
      if (axis == 0) {
        lat += delta;
      } else {
        lon += delta;
      }
    }
    points.add(LatLng(lat / 1e6, lon / 1e6));
  }
  return points;
}
