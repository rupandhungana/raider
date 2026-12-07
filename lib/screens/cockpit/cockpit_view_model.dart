import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/place_repository.dart';
import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/route_repository.dart';
import '../../data/repositories/sensor_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/location_service.dart';
import '../../domain/logic/crash_detector.dart';
import '../../domain/logic/geo.dart';
import '../../domain/logic/guidance.dart';
import '../../domain/logic/lean_filter.dart';
import '../../domain/logic/ride_recorder.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/nav_route.dart';
import '../../domain/models/ride.dart';
import '../../shared/widgets/osm_map.dart';

/// Runs a ride: GPS speed and track, lean from the motion sensors, crash
/// detection, and turn-by-turn guidance when there is a [trip].
///
/// In developer mode a Simulate button feeds the same pipeline with fixes at
/// [simulatedKmh], along the trip's route or round a slow loop, so rides can
/// be tried at a desk or on the Simulator.
class CockpitViewModel extends ChangeNotifier {
  CockpitViewModel({
    required this._rides,
    required this._settings,
    required this._sensors,
    required this._routes,
    required this._places,
    this.trip,
  }) : _route = trip?.route,
       _startedAt = DateTime.now() {
    _settings.addListener(notifyListeners);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    unawaited(_start());
  }

  final RideRepository _rides;
  final SettingsRepository _settings;
  final SensorRepository _sensors;
  final RouteRepository _routes;
  final PlaceRepository _places;
  final Trip? trip;
  final DateTime _startedAt;

  final _recorder = RideRecorder();
  final _lean = LeanFilter();
  final _crash = CrashDetector();
  late final Timer _clock;
  Timer? _simTimer;
  StreamSubscription<Fix>? _fixSub;
  StreamSubscription<Object?>? _motionSub;
  bool _finished = false;
  DateTime? _lastMotionPublishAt;

  static const simulatedKmh = 45.0;
  static const _simTick = Duration(milliseconds: 500);
  static const _leanTrackMinMs =
      3.0; // only count lean while moving, about 10 km/h
  static const _motionPublishInterval = Duration(milliseconds: 100);

  AppSettings get settings => _settings.settings;

  // Readouts

  Duration _elapsed = Duration.zero;

  /// Ride time on the clock, not counting pauses.
  Duration get elapsed => _elapsed;
  GpsState get gps => simulating ? GpsState.good : _recorder.gps;

  /// True when the rider still has to choose Always in location settings.
  /// Recording works either way, but the screen-locked case needs it.
  bool _backgroundGranted = true;
  bool get needsBackgroundAccess => !_backgroundGranted && !simulating;
  bool _backgroundNeedsSettings = false;
  bool get backgroundAccessNeedsSettings =>
      _backgroundNeedsSettings || _sensors.backgroundAccessRequiresSettings;
  bool _requestingBackgroundAccess = false;
  bool get requestingBackgroundAccess => _requestingBackgroundAccess;
  bool _needsLocationRationale = false;
  bool get needsLocationRationale => _needsLocationRationale && !simulating;
  bool _permanentlyDenied = false;
  bool get permanentlyDenied => _permanentlyDenied;
  bool _requestingAccess = false;
  bool _refreshingAccess = false;
  Ride? _savedRide;

  /// Current speed in km/h, or null while there is no trustworthy fix.
  double? get speedKmh =>
      _recorder.speed == null ? null : _recorder.speed! * 3.6;
  double get distanceKm => _recorder.distanceM / 1000;
  Duration get moving => _recorder.moving;
  double get topKmh => _recorder.topSpeed * 3.6;
  double get averageKmh => moving.inMilliseconds == 0
      ? 0
      : distanceKm / (moving.inMilliseconds / 3600000);
  bool get paused => _recorder.paused;
  LatLng? get position => _recorder.position;

  /// Degrees from upright, positive to the right.
  double get lean => _lean.lean;
  bool _motionAvailable = true;
  bool get motionAvailable => _motionAvailable;
  int _maxLeft = 0, _maxRight = 0;
  int get maxLeanLeft => _maxLeft;
  int get maxLeanRight => _maxRight;

  /// A short line about the GPS when it isn't giving good fixes.
  String? get gpsMessage => switch (gps) {
    GpsState.searching => 'Waiting for GPS',
    GpsState.weak => 'Weak GPS signal',
    GpsState.lost => 'GPS signal lost',
    GpsState.off => 'Location Services are off',
    GpsState.denied => 'Location access is off',
    GpsState.good => null,
  };

  bool get canOpenSettings =>
      (_recorder.gps == GpsState.denied && !_needsLocationRationale) ||
      _recorder.gps == GpsState.off;

  // Safety

  bool _crashSuspected = false;

  /// True while the "Are you OK?" countdown should show.
  bool get crashSuspected => _crashSuspected;

  void dismissCrash() {
    if (_finished) return;
    _crashSuspected = false;
    notifyListeners();
  }

  // Simulation

  bool _simulating = false;
  bool get simulating => _simulating;
  DateTime _simTime = DateTime.now();
  double _simAlong = 0, _simHeading = 0;
  LatLng? _simAt;

  void toggleSimulation() {
    if (_finished) return;
    _simulating = !_simulating;
    _simTimer?.cancel();
    if (_simulating) {
      _simTime = DateTime.now();
      _simTimer = Timer.periodic(_simTick, (_) => _simulateFix());
    }
    notifyListeners();
  }

  void _simulateFix() {
    final v = simulatedKmh / 3.6;
    final step = v * _simTick.inMilliseconds / 1000;
    _simTime = _simTime.add(_simTick);
    var speed = v;
    LatLng at;
    final path = trip?.route;
    if (path != null && path.points.length > 1) {
      _simAlong = math.min(_simAlong + step, path.lengthM);
      at = pointAlong(path.points, path.cumulative, _simAlong);
      if (_simAlong >= path.lengthM) speed = 0;
    } else {
      final from =
          _simAt ?? _recorder.position ?? _sensors.lastFix?.point ?? kathmandu;
      _simHeading += 0.015;
      at = LatLng(
        from.latitude + step * math.cos(_simHeading) / 111320,
        from.longitude +
            step *
                math.sin(_simHeading) /
                (111320 * math.cos(from.latitude * math.pi / 180)),
      );
    }
    _simAt = at;
    _onFix(
      Fix(point: at, time: _simTime, accuracyM: 5, speed: speed),
      simulated: true,
    );
  }

  // Guidance

  NavRoute? _route;
  NavRoute? get route => _route;
  RouteFix? _fix;
  bool _arrived = false;
  bool get arrived => _arrived;
  bool _rerouting = false;
  bool get rerouting => _rerouting;
  int _offRouteFixes = 0;
  DateTime? _lastReroute;
  double? _alertedOffset;
  LatLng? _previous;
  double? _course;

  static const _arriveM = 30.0;
  static const _offRouteM = 45.0;
  static const _offRouteFixesNeeded = 3;
  static const _rerouteEvery = Duration(seconds: 10);
  static const _turnAlertM = 60.0;

  /// The next turn, while guiding.
  Upcoming? get upcoming => _route == null || _fix == null || _arrived
      ? null
      : nextInstruction(_route!, _fix!.alongM);
  double get remainingM => _route == null
      ? 0
      : (_fix == null ? _route!.lengthM : remainingOn(_route!, _fix!.alongM));
  double get remainingS => _route == null
      ? 0
      : _route!.durationS * remainingM / math.max(_route!.lengthM, 1);

  /// The part of the route still ahead.
  List<LatLng> get routeAhead {
    final r = _route;
    if (r == null) return const [];
    final f = _fix;
    return f == null ? r.points : [f.point, ...r.points.skip(f.index + 1)];
  }

  /// Which way the bike is heading, for the map: along the route when on it, otherwise its course.
  double? get heading {
    final f = _fix;
    if (f != null && f.offRouteM < _offRouteM) return f.bearing;
    return _course ?? f?.bearing;
  }

  void _guide(LatLng position) {
    final prev = _previous;
    if (prev != null && haversine(prev, position) > 3)
      _course = bearing(prev, position);
    _previous = position;

    final route = _route;
    final destination = trip?.destination;
    if (route == null || destination == null) return;
    final at = locate(route, position, hint: _fix?.index ?? 0);
    _fix = at;
    if (_arrived) return;

    if (haversine(position, destination) < _arriveM ||
        remainingOn(route, at.alongM) < _arriveM) {
      _arrived = true;
      unawaited(HapticFeedback.heavyImpact());
      return;
    }

    final next = nextInstruction(route, at.alongM);
    if (next != null &&
        next.distanceM < _turnAlertM &&
        _alertedOffset != next.instruction.offsetM) {
      _alertedOffset = next.instruction.offsetM;
      unawaited(HapticFeedback.heavyImpact());
    }

    _offRouteFixes = gps == GpsState.good && at.offRouteM > _offRouteM
        ? _offRouteFixes + 1
        : 0;
    final now = DateTime.now();
    final due =
        _lastReroute == null || now.difference(_lastReroute!) > _rerouteEvery;
    if (_offRouteFixes >= _offRouteFixesNeeded && !_rerouting && due) {
      _offRouteFixes = 0;
      _lastReroute = now;
      unawaited(_reroute(position, destination));
    }
  }

  Future<void> _reroute(LatLng from, LatLng to) async {
    _rerouting = true;
    notifyListeners();
    try {
      _route = await _routes.reroute(
        from,
        to,
        trip!.style,
        headingDeg: _course,
      );
      _fix = null;
      _alertedOffset = null;
    } on Exception {
      // Keep guiding on the old route; the next off-route fixes try again.
    } finally {
      _rerouting = false;
      if (!_finished) notifyListeners();
    }
  }

  // Recording

  Future<void> _start() async {
    _startMotion();
    final access = await _sensors.checkAccess();
    if (_finished) return;
    await _applyAccess(access, afterPrompt: false);
  }

  void _startMotion() {
    if (_finished || _motionSub != null) return;
    _motionSub = _sensors.motion().listen(
      (sample) {
        if (_finished) return;
        _lean.add(sample.gx, sample.gy, sample.gz, timestamp: sample.timestamp);
        var shouldNotify = _shouldPublishMotion(sample.timestamp);
        if (settings.crashDetection &&
            !_crashSuspected &&
            _crash.motion(
              userAcceleration: sample.userAcceleration,
              lean: _lean.lean,
              now: DateTime.now(),
            )) {
          _crashSuspected = true;
          unawaited(HapticFeedback.heavyImpact());
          shouldNotify = true;
        }
        if (shouldNotify) notifyListeners();
      },
      onError: (_) {
        _motionAvailable = false;
        if (!_finished) notifyListeners();
      },
      onDone: () => _motionSub = null,
    );
  }

  void _startFixes() {
    if (_finished || _fixSub != null) return;
    late final StreamSubscription<Fix> subscription;
    subscription = _sensors.fixes().listen(
      (fix) {
        if (!_finished && !_simulating) _onFix(fix);
      },
      onError: (_) {
        if (!identical(_fixSub, subscription)) return;
        _fixSub = null;
        unawaited(subscription.cancel());
        _recorder.gps = GpsState.lost;
        _recorder.speed = null;
        if (!_finished) notifyListeners();
      },
      onDone: () {
        if (!identical(_fixSub, subscription)) return;
        _fixSub = null;
        _recorder.gps = GpsState.lost;
        _recorder.speed = null;
        if (!_finished) notifyListeners();
      },
    );
    _fixSub = subscription;
  }

  Future<void> _applyAccess(
    LocationAccess access, {
    required bool afterPrompt,
  }) async {
    if (_finished) return;
    if (access != LocationAccess.granted) {
      _setUnavailableAccess(access, afterPrompt: afterPrompt);
      notifyListeners();
      return;
    }
    _needsLocationRationale = false;
    _permanentlyDenied = false;
    _recorder.gps = GpsState.searching;
    _startFixes();

    _backgroundGranted = await _sensors.checkBackgroundAccess();
    _backgroundNeedsSettings =
        !_backgroundGranted && _sensors.backgroundAccessRequiresSettings;
    if (_finished) return;
    notifyListeners();
  }

  void _setUnavailableAccess(
    LocationAccess access, {
    required bool afterPrompt,
  }) {
    _recorder.gps = access == LocationAccess.off
        ? GpsState.off
        : GpsState.denied;
    _recorder.speed = null;
    _needsLocationRationale = access == LocationAccess.denied && !afterPrompt;
    _permanentlyDenied = access == LocationAccess.deniedForever;
  }

  /// Requests OS location permission after the rider has seen why it is needed.
  Future<void> requestLocationAccess() async {
    if (_finished || _requestingAccess || _fixSub != null) return;
    _requestingAccess = true;
    try {
      final access = await _sensors.ensureAccess();
      await _applyAccess(access, afterPrompt: true);
    } finally {
      _requestingAccess = false;
    }
  }

  Future<void> openLocationSettings() =>
      _sensors.openSettings(locationServices: _recorder.gps == GpsState.off);

  /// Requests background access only after the rider sees its explanation.
  Future<void> handleBackgroundAccessAction() async {
    if (_finished || _backgroundGranted || _requestingBackgroundAccess) return;
    _requestingBackgroundAccess = true;
    notifyListeners();
    try {
      if (backgroundAccessNeedsSettings) {
        await _sensors.openSettings();
        return;
      }
      _backgroundGranted = await _sensors.requestBackgroundAccess();
      _backgroundNeedsSettings = !_backgroundGranted;
    } finally {
      _requestingBackgroundAccess = false;
      if (!_finished) notifyListeners();
    }
  }

  /// Rechecks access and restarts the GPS stream after returning from Settings.
  Future<void> onAppResumed() async {
    if (_finished || _refreshingAccess || _requestingAccess) return;
    _refreshingAccess = true;
    try {
      final access = await _sensors.checkAccess();
      if (_finished) return;
      _stopFixes();
      if (access != LocationAccess.granted) {
        _setUnavailableAccess(access, afterPrompt: true);
      } else {
        _needsLocationRationale = false;
        _permanentlyDenied = false;
        _recorder.gps = GpsState.searching;
        _recorder.speed = null;
        _startFixes();
        _backgroundGranted = await _sensors.checkBackgroundAccess();
        _backgroundNeedsSettings =
            !_backgroundGranted && _sensors.backgroundAccessRequiresSettings;
      }
      if (!_finished) notifyListeners();
    } finally {
      _refreshingAccess = false;
    }
  }

  void _stopFixes() {
    final subscription = _fixSub;
    _fixSub = null;
    unawaited(subscription?.cancel());
  }

  void _onFix(Fix fix, {bool simulated = false}) {
    if (_finished) return;
    _recorder.add(
      fix,
      lean: _motionAvailable && !simulated ? _lean.lean : null,
    );
    _crash.speed(_recorder.speed, DateTime.now());
    final speed = _recorder.speed ?? 0;
    // Lean below walking pace is the bike being wheeled or parked, not a corner.
    if (speed >= _leanTrackMinMs && !paused) {
      if (lean < 0) _maxLeft = math.max(_maxLeft, (-lean).round());
      if (lean > 0) _maxRight = math.max(_maxRight, lean.round());
    }
    if (_recorder.position != null) _guide(_recorder.position!);
    notifyListeners();
  }

  bool _shouldPublishMotion(DateTime timestamp) {
    final previous = _lastMotionPublishAt;
    if (previous != null &&
        timestamp.difference(previous) < _motionPublishInterval) {
      return false;
    }
    _lastMotionPublishAt = timestamp;
    return true;
  }

  void _tick() {
    if (_finished) return;
    if (!paused) _elapsed += const Duration(seconds: 1);
    if (!_simulating) _recorder.checkStale(DateTime.now());
    // Redraw at least once a second for the ride clock.
    notifyListeners();
  }

  void togglePause() {
    if (_finished) return;
    _recorder.paused = !_recorder.paused;
    notifyListeners();
  }

  /// Takes the current lean as upright, for a phone mounted at an angle.
  void calibrate() {
    if (_finished) return;
    _lean.calibrate();
    notifyListeners();
  }

  void _stop() {
    if (_finished) return;
    _finished = true;
    _clock.cancel();
    _simTimer?.cancel();
    _simTimer = null;
    unawaited(_fixSub?.cancel());
    _fixSub = null;
    unawaited(_motionSub?.cancel());
    _motionSub = null;
  }

  /// Stops recording without saving.
  void discard() => _stop();

  /// Saves the ride and returns it. A free ride is then named after where it started and ended.
  Ride finish() {
    _stop();
    if (_savedRide != null) return _savedRide!;
    final destination = trip?.destinationName;
    final ride = Ride(
      id: 'ride-${_startedAt.millisecondsSinceEpoch}',
      startedAt: _startedAt,
      moving: moving,
      distanceKm: distanceKm,
      topKmh: topKmh,
      maxLeanLeft: _maxLeft,
      maxLeanRight: _maxRight,
      route: destination == null ? 'Free ride' : 'To $destination',
      bikeName: settings.bikeName,
    );
    _savedRide = ride;
    final points = List.of(_recorder.points);
    _rides.add(ride, points);
    if (destination == null && points.length > 1)
      unawaited(_name(ride.id, points));
    return ride;
  }

  Future<void> _name(String id, List<RoutePoint> points) async {
    final start = await _places.describe(
      LatLng(points.first.lat, points.first.lon),
    );
    final end = await _places.describe(
      LatLng(points.last.lat, points.last.lon),
    );
    if (start == null || end == null) return;
    _rides.rename(
      id,
      start.name == end.name
          ? 'Around ${start.name}'
          : '${start.name} to ${end.name}',
    );
  }

  @override
  void dispose() {
    _stop();
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
