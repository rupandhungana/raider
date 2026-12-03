import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/app_settings.dart';
import '../models/nav_route.dart';
import 'geo.dart';

const _metresPerDegree = 111320.0;

/// Past this distance from the local search window, look along the whole route.
const _fullScanM = 60.0;

/// Where a position sits on a route.
class RouteFix {
  const RouteFix({
    required this.index,
    required this.alongM,
    required this.offRouteM,
    required this.bearing,
    required this.point,
  });

  /// Index of the route segment the position snaps to.
  final int index;

  /// Distance travelled along the route, in metres.
  final double alongM;

  /// How far the position is from the route.
  final double offRouteM;

  /// Direction of travel along the route at that point.
  final double bearing;

  /// The snapped point on the route.
  final LatLng point;
}

/// Snaps a position onto the route. Searches near [hint] (the last segment)
/// first, which keeps the match from jumping to another part of a route that
/// passes close to itself.
RouteFix locate(NavRoute route, LatLng position, {int hint = 0}) {
  final points = route.points;
  final last = points.length - 1;
  if (last < 1) {
    final only = points.isEmpty ? position : points.first;
    return RouteFix(index: 0, alongM: 0, offRouteM: haversine(only, position), bearing: 0, point: only);
  }
  final kx = math.cos(position.latitude * math.pi / 180) * _metresPerDegree;

  // A flat projection in metres around the position; exact enough over one segment.
  ({int index, double t, double d}) scan(int from, int to) {
    var best = (index: from, t: 0.0, d: double.infinity);
    for (var i = from; i < to; i++) {
      final a = points[i], b = points[i + 1];
      final ax = (a.longitude - position.longitude) * kx;
      final ay = (a.latitude - position.latitude) * _metresPerDegree;
      final dx = (b.longitude - a.longitude) * kx;
      final dy = (b.latitude - a.latitude) * _metresPerDegree;
      final len2 = dx * dx + dy * dy;
      final t = len2 > 0 ? (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0) : 0.0;
      final d = math.sqrt(math.pow(ax + t * dx, 2) + math.pow(ay + t * dy, 2));
      if (d < best.d) best = (index: i, t: t, d: d);
    }
    return best;
  }

  var best = scan(math.max(0, hint - 5), math.min(last, hint + 120));
  if (best.d > _fullScanM) {
    final all = scan(0, last);
    if (all.d < best.d) best = all;
  }

  final a = points[best.index], b = points[best.index + 1];
  // Duplicate points would give no direction; look ahead to the next distinct one.
  var ahead = best.index + 1;
  while (ahead < last && points[ahead] == a) {
    ahead++;
  }
  final c = route.cumulative;
  return RouteFix(
    index: best.index,
    alongM: c[best.index] + best.t * (c[best.index + 1] - c[best.index]),
    offRouteM: best.d,
    bearing: bearing(a, points[ahead]),
    point: LatLng(a.latitude + best.t * (b.latitude - a.latitude), a.longitude + best.t * (b.longitude - a.longitude)),
  );
}

class Upcoming {
  const Upcoming(this.instruction, this.distanceM, this.then);

  final Instruction instruction;
  final double distanceM;

  /// The maneuver after this one, if any.
  final Instruction? then;
}

/// The next maneuver ahead of [alongM], and the one after it.
Upcoming? nextInstruction(NavRoute route, double alongM) {
  final list = route.instructions;
  final i = list.indexWhere((item) => item.maneuver != Maneuver.depart && item.offsetM > alongM + 2);
  if (i < 0) return null;
  return Upcoming(list[i], list[i].offsetM - alongM, i + 1 < list.length ? list[i + 1] : null);
}

double remainingOn(NavRoute route, double alongM) => math.max(0, route.lengthM - alongM);

/// Distance to a turn, rounded the way navigation apps call it out: "200 m", "1.2 km", "500 ft".
({String value, String unit}) formatNavDistance(double metres, Units units) {
  if (units == Units.metric) {
    final rounded = metres < 100 ? math.max(10, (metres / 10).round() * 10) : (metres / 50).round() * 50;
    if (rounded < 1000) return (value: '$rounded', unit: 'm');
    final km = metres / 1000;
    return (value: km < 10 ? km.toStringAsFixed(1) : '${km.round()}', unit: 'km');
  }
  final feet = math.max(50, (metres * 3.28084 / 50).round() * 50);
  if (feet < 1000) return (value: '$feet', unit: 'ft');
  final miles = metres / 1609.344;
  return (value: miles < 10 ? miles.toStringAsFixed(1) : '${miles.round()}', unit: 'mi');
}
