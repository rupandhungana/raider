import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/ride.dart';
import 'geo.dart';

/// One reading from the location service.
class Fix {
  const Fix({
    required this.point,
    required this.time,
    required this.accuracyM,
    this.speed,
  });

  final LatLng point;
  final DateTime time;

  /// Horizontal accuracy in metres.
  final double accuracyM;

  /// Ground speed in m/s as the GPS measured it, or null when it didn't.
  final double? speed;
}

/// - [searching]: waiting for the first fix
/// - [good]: accurate enough to record distance
/// - [weak]: speed is shown but distance is not recorded
/// - [lost]: no fix for several seconds
/// - [off], [denied]: location services unavailable
enum GpsState { searching, good, weak, lost, off, denied }

/// Turns GPS fixes into a ride: distance, moving time, top speed and the track.
///
/// Ported from the Expo app's recorder. Fixes worse than [usableAccuracyM] are
/// ignored; between that and [goodAccuracyM] the speed is shown but nothing is
/// recorded. Distance only counts while moving, and jumps faster than
/// [maxPlausibleMs] are treated as GPS glitches.
class RideRecorder {
  static const goodAccuracyM = 30.0;
  static const usableAccuracyM = 65.0;
  static const staleAfter = Duration(seconds: 5);
  static const _maxStepMs = 5000;
  static const movingMs = 0.8; // about 3 km/h; slower counts as stopped
  static const _noiseFloorMs = 0.5;
  static const maxPlausibleMs = 90.0; // about 320 km/h

  GpsState gps = GpsState.searching;

  /// Current ground speed in m/s, or null when there is no trustworthy fix.
  double? speed;
  double distanceM = 0;
  Duration moving = Duration.zero;
  double topSpeed = 0;
  bool paused = false;

  /// The latest usable position, for guidance and for a crash alert.
  LatLng? position;
  DateTime? _lastFixAt;
  RoutePoint? _last;
  final List<RoutePoint> points = [];

  /// Folds one fix into the ride. [lean] is the current lean in degrees, stored on the point.
  void add(Fix fix, {double? lean}) {
    _lastFixAt = fix.time;
    if (fix.accuracyM > usableAccuracyM) {
      gps = GpsState.weak;
      speed = null;
      return;
    }
    final t = fix.time.millisecondsSinceEpoch;
    final prev = _last;
    if (prev != null && t <= prev.time) return;

    final dt = prev == null ? 0 : math.min(t - prev.time, _maxStepMs);
    final step = prev == null
        ? 0.0
        : haversine(LatLng(prev.lat, prev.lon), fix.point);
    if (!paused &&
        prev != null &&
        dt > 0 &&
        step / (dt / 1000) >= maxPlausibleMs)
      return;
    var v = fix.speed != null && fix.speed! >= 0
        ? fix.speed!
        : (dt > 0 ? step / (dt / 1000) : 0.0);
    if (v < _noiseFloorMs) v = 0;
    final point = RoutePoint(
      lat: fix.point.latitude,
      lon: fix.point.longitude,
      time: t,
      speed: v,
      lean: lean == null || !lean.isFinite ? null : (lean * 10).round() / 10,
    );

    final good = fix.accuracyM <= goodAccuracyM;
    if (!paused && good) {
      if (prev != null && dt > 0 && v >= movingMs) {
        distanceM += step;
        moving += Duration(milliseconds: dt);
      }
      topSpeed = math.max(topSpeed, v);
      points.add(point);
    }
    // Track the last position even while paused, so resuming doesn't add the paused gap.
    _last = point;
    gps = good ? GpsState.good : GpsState.weak;
    speed = v;
    position = fix.point;
  }

  /// Marks the signal lost when no fix has arrived for a while. Returns true if that changed anything.
  bool checkStale(DateTime now) {
    final last = _lastFixAt;
    if (last == null ||
        gps == GpsState.lost ||
        now.difference(last) <= staleAfter)
      return false;
    gps = GpsState.lost;
    speed = null;
    return true;
  }
}
