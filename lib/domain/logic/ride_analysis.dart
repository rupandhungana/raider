import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/ride.dart';
import 'geo.dart';

/// Works out when traffic slows the rider (day, night, time of day), where they
/// stop, and how fast they ride, from the saved GPS tracks. Ported from the
/// Expo app's ride report.
const _stopKmh = 5.0;
const _crawlKmh = 15.0;
const _edgeMs = 45000; // ignore stops at the very start and end of a ride
const _hotspotM = 150.0;
const _nightFrom = 18.25; // about sunset in Kathmandu
const _nightTo = 6.0;

double _hourOf(DateTime t) => t.hour + t.minute / 60;
bool isNight(DateTime t) => _hourOf(t) >= _nightFrom || _hourOf(t) < _nightTo;

/// A place the rider stood still (a stop) or crawled along (stop-and-go traffic).
class Stop {
  const Stop(this.point, this.seconds, this.at);

  final LatLng point;
  final double seconds;
  final DateTime at;
}

/// Stops within 150 m of each other, grouped and ranked by time lost.
class Chokepoint {
  Chokepoint(this.point, this.seconds, this.times, {List<Stop>? stops})
    : stops = stops ?? const [];

  final LatLng point;
  double seconds;
  final List<DateTime> times;
  final List<Stop> stops;

  int get count => times.length;

  /// Filled in by reverse geocoding when the report is built; coordinates until then.
  String? name;
}

class RideStats {
  const RideStats({
    required this.ride,
    required this.points,
    required this.night,
    required this.stops,
    required this.crawls,
    required this.hardBrakes,
    required this.hardLaunches,
  });

  final Ride ride;
  final List<RoutePoint> points;
  final bool night;
  final List<Stop> stops;
  final List<Stop> crawls;
  final int hardBrakes;
  final int hardLaunches;

  double get stoppedSeconds => stops.fold(0, (s, x) => s + x.seconds);
}

class TimeBand {
  const TimeBand(this.label, this.hours, this.rides, this.kmh);

  final String label;
  final String hours;
  final int rides;

  /// Average moving speed, or null with no rides in the band.
  final double? kmh;
}

class ExcludedRide {
  const ExcludedRide(this.ride, this.reason);

  final Ride ride;
  final String reason;
}

class RideAnalysis {
  const RideAnalysis({
    required this.rides,
    required this.excluded,
    required this.bands,
    required this.chokepoints,
    List<Chokepoint>? allChokepoints,
    required this.crawls,
    required this.histogram,
  }) : _allChokepoints = allChokepoints;

  /// Oldest first.
  final List<RideStats> rides;
  final List<ExcludedRide> excluded;
  final List<TimeBand> bands;
  final List<Chokepoint> chokepoints;
  final List<Chokepoint>? _allChokepoints;
  final List<Stop> crawls;

  /// Every chokepoint found across all kept rides, ranked by time lost.
  List<Chokepoint> get allChokepoints => _allChokepoints ?? chokepoints;

  /// Seconds spent in each 10 km/h band, 0 to 110+.
  final List<double> histogram;

  List<RideStats> get dayRides => rides.where((r) => !r.night).toList();
  List<RideStats> get nightRides => rides.where((r) => r.night).toList();
  double? get dayKmh => _speedOf(dayRides);
  double? get nightKmh => _speedOf(nightRides);
  double get totalKm => rides.fold(0, (s, r) => s + r.ride.distanceKm);
  Duration get moving => rides.fold(Duration.zero, (s, r) => s + r.ride.moving);
  double get stoppedSeconds => rides.fold(0, (s, r) => s + r.stoppedSeconds);
  double get topKmh => rides.fold(0, (s, r) => math.max(s, r.ride.topKmh));
  int get hardBrakes => rides.fold(0, (s, r) => s + r.hardBrakes);
  int get hardLaunches => rides.fold(0, (s, r) => s + r.hardLaunches);
  int get maxLeanLeft =>
      rides.fold(0, (s, r) => math.max(s, r.ride.maxLeanLeft));
  int get maxLeanRight =>
      rides.fold(0, (s, r) => math.max(s, r.ride.maxLeanRight));
}

/// Moving speed over a group of rides: total distance over total moving time.
double? _speedOf(List<RideStats> group) {
  final km = group.fold<double>(0, (s, r) => s + r.ride.distanceKm);
  final seconds =
      group.fold<int>(0, (s, r) => s + r.ride.moving.inMilliseconds) / 1000;
  return seconds > 0 ? km / (seconds / 3600) : null;
}

String? _exclusionReason(Ride ride, List<RoutePoint> points) {
  if (points.isEmpty) return 'No GPS points';
  final moving = points.where((p) => p.speedKmh > 3).toList();
  final simulated =
      moving.isNotEmpty &&
      moving.where((p) => p.speedKmh >= 44 && p.speedKmh <= 46).length /
              moving.length >
          0.8;
  if (simulated) return 'Simulated ride';
  if (ride.distanceKm < 0.5) return 'Under 0.5 km (test)';
  if (ride.topKmh > 160) return 'Impossible top speed (GPS glitch)';
  if (math.max(ride.maxLeanLeft, ride.maxLeanRight) > 70)
    return 'Impossible lean (sensor glitch)';
  return null;
}

/// Removes fixes that imply more than 160 km/h since the previous one.
List<RoutePoint> _dropJumps(List<RoutePoint> points) {
  final out = <RoutePoint>[];
  for (final p in points) {
    final prev = out.isEmpty ? null : out.last;
    if (prev == null) {
      out.add(p);
      continue;
    }
    final seconds = math.max((p.time - prev.time) / 1000, 0.1);
    if (haversine(LatLng(prev.lat, prev.lon), LatLng(p.lat, p.lon)) /
            seconds *
            3.6 <=
        160)
      out.add(p);
  }
  return out;
}

/// Runs of consecutive fixes at or above [minKmh] and below [maxKmh] lasting [minSeconds].
List<Stop> _runs(
  List<RoutePoint> pts,
  double minKmh,
  double maxKmh,
  double minSeconds,
) {
  final found = <Stop>[];
  bool inside(RoutePoint p) => p.speedKmh >= minKmh && p.speedKmh < maxKmh;
  var i = 0;
  while (i < pts.length) {
    if (!inside(pts[i])) {
      i++;
      continue;
    }
    var j = i;
    while (j + 1 < pts.length && inside(pts[j + 1])) {
      j++;
    }
    final seconds = (pts[j].time - pts[i].time) / 1000;
    final clear =
        pts[i].time > pts.first.time + _edgeMs &&
        pts[j].time < pts.last.time - _edgeMs;
    if (seconds >= minSeconds && clear) {
      final run = pts.sublist(i, j + 1);
      found.add(
        Stop(
          LatLng(
            run.fold<double>(0, (s, p) => s + p.lat) / run.length,
            run.fold<double>(0, (s, p) => s + p.lon) / run.length,
          ),
          seconds,
          DateTime.fromMillisecondsSinceEpoch(pts[i].time),
        ),
      );
    }
    i = j + 1;
  }
  return found;
}

({int brakes, int launches}) _hardEvents(List<RoutePoint> pts) {
  var brakes = 0, launches = 0, last = -1 << 52;
  for (var k = 2; k < pts.length; k++) {
    final dt = (pts[k].time - pts[k - 2].time) / 1000;
    if (dt <= 0 || dt > 4 || pts[k].time - last < 5000) continue;
    final accel = (pts[k].speed - pts[k - 2].speed) / dt;
    if (accel <= -3.5) {
      brakes++;
      last = pts[k].time;
    } else if (accel >= 3) {
      launches++;
      last = pts[k].time;
    }
  }
  return (brakes: brakes, launches: launches);
}

/// Analyses every ride whose track [pointsFor] returns.
RideAnalysis analyseRides(
  List<Ride> rides,
  List<RoutePoint> Function(String id) pointsFor,
) {
  final kept = <RideStats>[];
  final excluded = <ExcludedRide>[];
  for (final ride in rides) {
    final raw = pointsFor(ride.id);
    final reason = _exclusionReason(ride, raw);
    if (reason != null) {
      excluded.add(ExcludedRide(ride, reason));
      continue;
    }
    final points = _dropJumps(raw);
    final events = _hardEvents(points);
    kept.add(
      RideStats(
        ride: ride,
        points: points,
        night: isNight(ride.startedAt),
        stops: _runs(points, 0, _stopKmh, 15),
        crawls: _runs(points, _stopKmh, _crawlKmh, 30),
        hardBrakes: events.brakes,
        hardLaunches: events.launches,
      ),
    );
  }
  kept.sort((a, b) => a.ride.startedAt.compareTo(b.ride.startedAt));

  final bands = [
    for (final (label, hours, from, to) in [
      ('Late night', '12 to 6 AM', 0, 6),
      ('Morning', '6 to 10 AM', 6, 10),
      ('Midday', '10 AM to 4 PM', 10, 16),
      ('Evening', '4 to 8 PM', 16, 20),
      ('Night', '8 PM to 12 AM', 20, 24),
    ])
      () {
        final group = kept
            .where(
              (r) =>
                  _hourOf(r.ride.startedAt) >= from &&
                  _hourOf(r.ride.startedAt) < to,
            )
            .toList();
        return TimeBand(label, hours, group.length, _speedOf(group));
      }(),
  ];

  final spots = <Chokepoint>[];
  final stops = kept.expand((r) => r.stops).toList()
    ..sort((a, b) => b.seconds.compareTo(a.seconds));
  for (final stop in stops) {
    final near = spots
        .where((s) => haversine(s.point, stop.point) < _hotspotM)
        .firstOrNull;
    if (near != null) {
      near.seconds += stop.seconds;
      near.times.add(stop.at);
      near.stops.add(stop);
    } else {
      spots.add(Chokepoint(stop.point, stop.seconds, [stop.at], stops: [stop]));
    }
  }
  spots.sort((a, b) => b.seconds.compareTo(a.seconds));

  final crawls = kept.expand((r) => r.crawls).toList()
    ..sort((a, b) => b.seconds.compareTo(a.seconds));

  final histogram = List<double>.filled(12, 0);
  for (final r in kept) {
    for (var k = 1; k < r.points.length; k++) {
      final dt = math.min(
        (r.points[k].time - r.points[k - 1].time) / 1000,
        5.0,
      );
      histogram[math.min(11, r.points[k].speedKmh ~/ 10)] += dt;
    }
  }

  return RideAnalysis(
    rides: kept,
    excluded: excluded,
    bands: bands,
    chokepoints: spots.take(5).toList(),
    allChokepoints: List.unmodifiable(spots),
    crawls: crawls.take(3).toList(),
    histogram: histogram,
  );
}

/// Time-of-day windows matching the speed bands in [analyseRides].
enum ChokepointTimeFilter {
  all('All', null, null),
  lateNight('Late night', 0, 6),
  morning('Morning', 6, 10),
  midday('Midday', 10, 16),
  evening('Evening', 16, 20),
  night('Night', 20, 24);

  const ChokepointTimeFilter(this.label, this.startHour, this.endHour);

  final String label;
  final int? startHour;
  final int? endHour;
}

/// True when [time] falls in `[startHour, endHour)` (supports overnight wrap when `startHour >= endHour`).
bool matchesHourRange(DateTime time, {int? startHour, int? endHour}) {
  if (startHour == null || endHour == null) return true;
  final hour = time.hour;
  if (startHour < endHour) return hour >= startHour && hour < endHour;
  return hour >= startHour || hour < endHour;
}

/// Filters [chokepoints] by stop timestamps in `[startHour, endHour)` and recomputes
/// time lost for the matching stops, preserving place names and ranking by seconds lost.
List<Chokepoint> filterChokepoints(
  List<Chokepoint> chokepoints, {
  int? startHour,
  int? endHour,
}) {
  if (startHour == null || endHour == null) {
    return List<Chokepoint>.from(chokepoints)
      ..sort((a, b) => b.seconds.compareTo(a.seconds));
  }
  final filtered = <Chokepoint>[];
  for (final spot in chokepoints) {
    if (spot.stops.isNotEmpty) {
      final matchingStops = [
        for (final stop in spot.stops)
          if (matchesHourRange(stop.at, startHour: startHour, endHour: endHour))
            stop,
      ];
      if (matchingStops.isEmpty) continue;
      final seconds = matchingStops.fold<double>(
        0,
        (sum, s) => sum + s.seconds,
      );
      final times = [for (final s in matchingStops) s.at];
      filtered.add(
        Chokepoint(spot.point, seconds, times, stops: matchingStops)
          ..name = spot.name,
      );
      continue;
    }

    final matchingTimes = [
      for (final at in spot.times)
        if (matchesHourRange(at, startHour: startHour, endHour: endHour)) at,
    ];
    if (matchingTimes.isEmpty) continue;
    final ratio = spot.times.isEmpty
        ? 0.0
        : matchingTimes.length / spot.times.length;
    filtered.add(
      Chokepoint(spot.point, spot.seconds * ratio, matchingTimes)
        ..name = spot.name,
    );
  }
  filtered.sort((a, b) => b.seconds.compareTo(a.seconds));
  return filtered;
}

/// Sorted distinct hours (0-23) present across [chokepoints] stop timestamps.
List<int> chokepointHours(List<Chokepoint> chokepoints) {
  final hours = <int>{};
  for (final spot in chokepoints) {
    for (final at in spot.times) {
      hours.add(at.hour);
    }
  }
  return hours.toList()..sort();
}
