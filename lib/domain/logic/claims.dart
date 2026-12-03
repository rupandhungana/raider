import 'package:latlong2/latlong.dart';

import '../models/ride.dart';

/// "Claimed" roads: the map is divided into roughly 45 m cells, and every cell
/// a ride passes through is claimed. Riding the same road twice claims nothing new.
const _cellDegrees = 0.0004;
const _cellKm = 0.045;

/// Rides whose start and end fall in the same roughly 500 m areas count as the same route.
const _routeDegrees = 0.005;

typedef _CellIndex = ({int lat, int lon});

_CellIndex _cellIndex(RoutePoint p, double size) => (lat: (p.lat / size).round(), lon: (p.lon / size).round());

String _routeCell(RoutePoint p, double size) {
  final idx = _cellIndex(p, size);
  return '${idx.lat}:${idx.lon}';
}

Set<_CellIndex> _uniqueClaimedCells(List<RideTrack> tracks) {
  final cells = <_CellIndex>{};
  for (final track in tracks) {
    for (final p in track.points) {
      cells.add(_cellIndex(p, _cellDegrees));
    }
  }
  return cells;
}

Map<String, List<RideTrack>> _groupRoutes(List<RideTrack> tracks) {
  final groups = <String, List<RideTrack>>{};
  for (final track in tracks) {
    if (track.points.isEmpty) continue;
    final key = '${_routeCell(track.points.first, _routeDegrees)}>${_routeCell(track.points.last, _routeDegrees)}';
    groups.putIfAbsent(key, () => []).add(track);
  }
  return groups;
}

class RideTrack {
  const RideTrack(this.ride, this.points);

  final Ride ride;
  final List<RoutePoint> points;
}

/// Total distance of unique 45 m road cells claimed across [tracks].
double claimedKmOf(List<RideTrack> tracks) => _uniqueClaimedCells(tracks).length * _cellKm;

/// Number of unique 45 m road cells claimed across [tracks].
int claimedCellCountOf(List<RideTrack> tracks) => _uniqueClaimedCells(tracks).length;

/// Polygon corners for each unique 45 m cell claimed across [tracks].
List<List<LatLng>> claimedCellPolygonsOf(List<RideTrack> tracks) {
  const half = _cellDegrees / 2;
  return [
    for (final cell in _uniqueClaimedCells(tracks))
      () {
        final centerLat = cell.lat * _cellDegrees;
        final centerLon = cell.lon * _cellDegrees;
        return [
          LatLng(centerLat - half, centerLon - half),
          LatLng(centerLat - half, centerLon + half),
          LatLng(centerLat + half, centerLon + half),
          LatLng(centerLat + half, centerLon - half),
        ];
      }(),
  ];
}

/// Number of distinct start-to-end routes across [tracks].
int uniqueRouteCountOf(List<RideTrack> tracks) => _groupRoutes(tracks).length;

enum RouteRanking {
  longest('Longest'),
  fastest('Fastest'),
  frequent('Most ridden');

  const RouteRanking(this.label);

  final String label;
}

class TopRoute {
  const TopRoute(this.ride, this.timesRidden);

  /// The most recent ride on this route for "most ridden"; otherwise the ranked ride itself.
  final Ride ride;
  final int timesRidden;
}

List<TopRoute> topRoutes(List<RideTrack> tracks, RouteRanking ranking, {int limit = 5}) {
  final groups = _groupRoutes(tracks);

  if (ranking == RouteRanking.frequent) {
    final ranked = [
      for (final group in groups.values)
        TopRoute(group.map((t) => t.ride).reduce((a, b) => a.startedAt.isAfter(b.startedAt) ? a : b), group.length),
    ];
    ranked.sort((a, b) {
      final byCount = b.timesRidden.compareTo(a.timesRidden);
      return byCount != 0 ? byCount : b.ride.startedAt.compareTo(a.ride.startedAt);
    });
    return ranked.take(limit).toList();
  }

  final timesRidden = {
    for (final group in groups.values)
      for (final t in group) t.ride.id: group.length,
  };
  double score(Ride r) => ranking == RouteRanking.longest ? r.distanceKm : r.averageKmh;
  final rides = [for (final t in tracks) t.ride]..sort((a, b) => score(b).compareTo(score(a)));
  return [for (final ride in rides.take(limit)) TopRoute(ride, timesRidden[ride.id] ?? 1)];
}
