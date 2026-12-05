import '../../domain/logic/ride_recorder.dart';
import '../services/location_service.dart';
import '../services/motion_service.dart';

/// The phone's GPS and motion sensors, and the last position seen, so a screen
/// can show the rider straight away while a fresh fix arrives.
class SensorRepository {
  SensorRepository({
    this._location = const LocationService(),
    this._motion = const MotionService(),
  });

  final LocationService _location;
  final MotionService _motion;

  Fix? _lastFix;
  Fix? get lastFix => _lastFix;

  Future<LocationAccess> checkAccess() => _location.checkAccess();

  Future<LocationAccess> ensureAccess() => _location.ensureAccess();

  bool get backgroundAccessRequiresSettings =>
      _location.backgroundAccessRequiresSettings;

  Future<bool> checkBackgroundAccess() => _location.checkBackgroundAccess();

  Future<bool> requestBackgroundAccess() =>
      _location.requestBackgroundAccess();

  Stream<Fix> fixes() => _location.fixes().map((fix) => _lastFix = fix);

  Stream<MotionSample> motion() => _motion.samples();

  /// The last known position at once (if any), then a fresh one.
  Stream<Fix> locate() async* {
    final known = _lastFix ?? await _location.lastKnown();
    if (known != null) yield _lastFix = known;
    yield _lastFix = await _location.current();
  }

  Future<void> openSettings({bool locationServices = false}) =>
      _location.openSettings(locationServices: locationServices);
}
