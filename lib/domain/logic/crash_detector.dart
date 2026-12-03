/// Watches for a crash while riding: a hard impact, or the bike lying over past
/// a normal lean for more than a moment. Only armed shortly after the bike was
/// moving, so dropping the phone at a standstill doesn't trigger it.
class CrashDetector {
  static const impactMs2 = 35.0; // about 3.5 g of sudden acceleration, gravity excluded
  static const tipOverDegrees = 65.0;
  static const tipOverFor = Duration(milliseconds: 1500);
  static const _movingMs = 4.0; // about 15 km/h
  static const _armedAfterMoving = Duration(seconds: 10);
  static const _cooldown = Duration(seconds: 60);

  DateTime? _lastMovingAt;
  DateTime? _tippedSince;
  DateTime? _cooldownUntil;

  /// Call with each speed reading in m/s.
  void speed(double? metresPerSecond, DateTime now) {
    if (metresPerSecond != null && metresPerSecond > _movingMs) _lastMovingAt = now;
  }

  /// Call with each motion sample. Returns true when a crash is suspected.
  bool motion({required double userAcceleration, required double lean, required DateTime now}) {
    final moving = _lastMovingAt;
    final cooling = _cooldownUntil != null && now.isBefore(_cooldownUntil!);
    if (cooling || moving == null || now.difference(moving) > _armedAfterMoving) {
      _tippedSince = null;
      return false;
    }
    if (lean.abs() > tipOverDegrees) {
      _tippedSince ??= now;
    } else {
      _tippedSince = null;
    }
    final impact = userAcceleration > impactMs2;
    final tipped = _tippedSince != null && now.difference(_tippedSince!) > tipOverFor;
    if (!impact && !tipped) return false;
    _cooldownUntil = now.add(_cooldown);
    _tippedSince = null;
    return true;
  }
}
