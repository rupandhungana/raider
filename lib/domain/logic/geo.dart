import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const _earthRadiusM = 6371000.0;

double _rad(double degrees) => degrees * math.pi / 180;
double _deg(double radians) => radians * 180 / math.pi;

/// Great-circle distance in metres.
double haversine(LatLng a, LatLng b) {
  final dLat = _rad(b.latitude - a.latitude);
  final dLon = _rad(b.longitude - a.longitude);
  final h =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusM * math.asin(math.sqrt(h));
}

/// Initial compass bearing from [a] to [b], in degrees clockwise from north (0 to 360).
double bearing(LatLng a, LatLng b) {
  final p1 = _rad(a.latitude), p2 = _rad(b.latitude);
  final dl = _rad(b.longitude - a.longitude);
  final y = math.sin(dl) * math.cos(p2);
  final x = math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Running distance in metres from the start of a path to each of its points.
List<double> cumulativeDistances(List<LatLng> points) {
  final out = List<double>.filled(points.length, 0);
  for (var i = 1; i < points.length; i++) {
    out[i] = out[i - 1] + haversine(points[i - 1], points[i]);
  }
  return out;
}

/// The position [metres] along a path, clamped to its ends. [cumulative] comes from [cumulativeDistances].
LatLng pointAlong(List<LatLng> points, List<double> cumulative, double metres) {
  final last = points.length - 1;
  if (last <= 0 || metres <= 0) return points.first;
  if (metres >= cumulative[last]) return points[last];
  var lo = 0, hi = last;
  while (hi - lo > 1) {
    final mid = (lo + hi) >> 1;
    if (cumulative[mid] <= metres) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  final span = cumulative[hi] - cumulative[lo];
  final t = span == 0 ? 0 : (metres - cumulative[lo]) / span;
  return LatLng(
    points[lo].latitude + (points[hi].latitude - points[lo].latitude) * t,
    points[lo].longitude + (points[hi].longitude - points[lo].longitude) * t,
  );
}

/// Evenly thins a series to at most [max] items, always keeping the first and last.
List<T> downsample<T>(List<T> items, int max) {
  if (items.length <= max) return items;
  final step = (items.length - 1) / (max - 1);
  return List.generate(max, (i) => items[(i * step).round()]);
}
