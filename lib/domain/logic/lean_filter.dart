import 'dart:math' as math;

/// Lean angle of a handlebar-mounted phone, in degrees (positive = leaning right).
///
/// Lean is the phone's rotation within its screen plane, measured from the
/// direction of gravity. Gravity is the accelerometer reading minus the user
/// acceleration the motion coprocessor separates out, so vibration and
/// cornering force mostly drop away. Because it's a rotation about the screen's
/// own axis, it reads the same in portrait and landscape. The first reading is
/// taken as upright, so the phone can be mounted at any angle; [calibrate]
/// re-zeros.
class LeanFilter {
  static const _smoothingSeconds = 0.22;
  static const _maxSmoothingGapSeconds = 0.5;
  static const _zeroDeadband = 2.0;

  /// Below this share of gravity in the screen plane the phone is near flat and the angle means nothing.
  static const _minInPlane = 0.45;

  double? _baseline;
  DateTime? _lastSampleAt;
  double lean = 0;

  /// Takes the next reading as upright.
  void calibrate() {
    _baseline = null;
    _lastSampleAt = null;
    lean = 0;
  }

  /// Folds in one reading of gravity in device axes (any consistent units).
  void add(double gx, double gy, double gz, {required DateTime timestamp}) {
    final magnitude = math.sqrt(gx * gx + gy * gy + gz * gz);
    if (magnitude == 0 ||
        math.sqrt(gx * gx + gy * gy) / magnitude < _minInPlane) {
      return;
    }
    final angle = math.atan2(gy, gx) * 180 / math.pi;
    final baseline = _baseline;
    if (baseline == null) {
      _baseline = angle;
      _lastSampleAt = timestamp;
      lean = 0;
      return;
    }

    final previousSampleAt = _lastSampleAt;
    if (previousSampleAt == null || !timestamp.isAfter(previousSampleAt)) {
      return;
    }
    _lastSampleAt = timestamp;

    final raw = _wrap(angle - baseline);
    final elapsedSeconds = math.min(
      timestamp.difference(previousSampleAt).inMicroseconds /
          Duration.microsecondsPerSecond,
      _maxSmoothingGapSeconds,
    );
    final alpha = 1 - math.exp(-elapsedSeconds / _smoothingSeconds);
    lean += _wrap(raw - lean) * alpha;
    if (lean.abs() < _zeroDeadband) lean = 0;
  }

  static double _wrap(double degrees) =>
      ((degrees + 180) % 360 + 360) % 360 - 180;
}

/// "23° R", "8° L", "0°"
String formatLean(double degrees) {
  final value = degrees.abs().round();
  if (value == 0) return '0°';
  return '$value° ${degrees > 0 ? 'R' : 'L'}';
}
