import 'dart:math' as math;

import '../models/garage_models.dart';

const double claimedCellMeters = 45;

/// Returns a world-style 45 m grid key without counting a point twice.
ClaimedCell claimCell(double latitude, double longitude) {
  final metersPerDegreeLat = 111320.0;
  final metersPerDegreeLon = metersPerDegreeLat * math.cos(latitude * math.pi / 180).abs();
  final row = (latitude * metersPerDegreeLat / claimedCellMeters).floor();
  final column = (longitude * metersPerDegreeLon / claimedCellMeters).floor();
  return ClaimedCell(row, column);
}

Set<ClaimedCell> claimUniqueCells(List<({double lat, double lon})> points) {
  final result = <String, ClaimedCell>{};
  for (final point in points) {
    final cell = claimCell(point.lat, point.lon);
    result.putIfAbsent(cell.id, () => cell);
  }
  return result.values.toSet();
}

List<MapRoute> rankRoutes(List<MapRoute> routes, String rankBy) {
  final ordered = [...routes];
  switch (rankBy) {
    case 'fastest':
      ordered.sort((a, b) => b.averageKmh.compareTo(a.averageKmh));
    case 'ridden':
      ordered.sort((a, b) => b.rideCount.compareTo(a.rideCount));
    default:
      ordered.sort((a, b) => b.distanceKm.compareTo(a.distanceKm));
  }
  return ordered;
}
