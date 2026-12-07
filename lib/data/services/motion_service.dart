import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// One motion reading: gravity in device axes and the size of the rider's own
/// acceleration on top of it, both in m/s².
class MotionSample {
  const MotionSample({
    required this.timestamp,
    required this.gx,
    required this.gy,
    required this.gz,
    required this.userAcceleration,
  });

  final DateTime timestamp;
  final double gx, gy, gz;
  final double userAcceleration;
}

/// Matches total and user-acceleration readings from the same sensor moment.
class MotionSampleSynchronizer {
  static const _maxTimestampSkew = Duration(milliseconds: 25);
  static const _maxPendingEvents = 4;

  final List<AccelerometerEvent> _total = [];
  final List<UserAccelerometerEvent> _user = [];

  MotionSample? addAccelerometer(AccelerometerEvent event) {
    _total.add(event);
    return _match();
  }

  MotionSample? addUserAccelerometer(UserAccelerometerEvent event) {
    _user.add(event);
    return _match();
  }

  MotionSample? _match() {
    var bestTotal = -1;
    var bestUser = -1;
    var bestSkew = _maxTimestampSkew.inMicroseconds + 1;
    for (var totalIndex = 0; totalIndex < _total.length; totalIndex++) {
      for (var userIndex = 0; userIndex < _user.length; userIndex++) {
        final skew = _total[totalIndex].timestamp
            .difference(_user[userIndex].timestamp)
            .inMicroseconds
            .abs();
        if (skew < bestSkew) {
          bestSkew = skew;
          bestTotal = totalIndex;
          bestUser = userIndex;
        }
      }
    }

    if (bestTotal >= 0) {
      final total = _total.removeAt(bestTotal);
      final user = _user.removeAt(bestUser);
      _discardStaleEvents();
      return MotionSample(
        timestamp: total.timestamp,
        gx: total.x - user.x,
        gy: total.y - user.y,
        gz: total.z - user.z,
        userAcceleration: math.sqrt(
          user.x * user.x + user.y * user.y + user.z * user.z,
        ),
      );
    }

    _discardStaleEvents();
    return null;
  }

  void _discardStaleEvents() {
    DateTime? latest;
    for (final event in _total) {
      if (latest == null || event.timestamp.isAfter(latest)) {
        latest = event.timestamp;
      }
    }
    for (final event in _user) {
      if (latest == null || event.timestamp.isAfter(latest)) {
        latest = event.timestamp;
      }
    }
    if (latest != null) {
      _total.removeWhere(
        (event) => latest!.difference(event.timestamp) > _maxTimestampSkew,
      );
      _user.removeWhere(
        (event) => latest!.difference(event.timestamp) > _maxTimestampSkew,
      );
    }
    if (_total.length > _maxPendingEvents) {
      _total.removeRange(0, _total.length - _maxPendingEvents);
    }
    if (_user.length > _maxPendingEvents) {
      _user.removeRange(0, _user.length - _maxPendingEvents);
    }
  }
}

/// The phone's motion sensors, through sensors_plus.
class MotionService {
  const MotionService();

  static const _period = Duration(milliseconds: 33);

  /// Gravity is the raw accelerometer minus the user acceleration iOS separates
  /// out with the gyroscope. Sensor readings are paired by their timestamps.
  Stream<MotionSample> samples() {
    late final StreamController<MotionSample> controller;
    StreamSubscription<UserAccelerometerEvent>? userSub;
    StreamSubscription<AccelerometerEvent>? totalSub;
    final synchronizer = MotionSampleSynchronizer();
    controller = StreamController<MotionSample>(
      onListen: () {
        userSub = userAccelerometerEventStream(samplingPeriod: _period).listen((
          event,
        ) {
          final sample = synchronizer.addUserAccelerometer(event);
          if (sample != null) controller.add(sample);
        }, onError: controller.addError);
        totalSub = accelerometerEventStream(samplingPeriod: _period).listen((
          event,
        ) {
          final sample = synchronizer.addAccelerometer(event);
          if (sample != null) controller.add(sample);
        }, onError: controller.addError);
      },
      onCancel: () async {
        await userSub?.cancel();
        await totalSub?.cancel();
      },
    );
    return controller.stream;
  }
}
