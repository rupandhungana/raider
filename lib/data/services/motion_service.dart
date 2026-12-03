import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// One motion reading: gravity in device axes and the size of the rider's own
/// acceleration on top of it, both in m/s².
class MotionSample {
  const MotionSample({required this.gx, required this.gy, required this.gz, required this.userAcceleration});

  final double gx, gy, gz;
  final double userAcceleration;
}

/// The phone's motion sensors, through sensors_plus.
class MotionService {
  const MotionService();

  static const _period = Duration(milliseconds: 33);

  /// Gravity is the raw accelerometer minus the user acceleration iOS separates
  /// out with the gyroscope. Emits on each accelerometer reading.
  Stream<MotionSample> samples() {
    late final StreamController<MotionSample> controller;
    StreamSubscription<UserAccelerometerEvent>? userSub;
    StreamSubscription<AccelerometerEvent>? totalSub;
    var ux = 0.0, uy = 0.0, uz = 0.0;
    controller = StreamController<MotionSample>(
      onListen: () {
        userSub = userAccelerometerEventStream(samplingPeriod: _period).listen((e) {
          ux = e.x;
          uy = e.y;
          uz = e.z;
        }, onError: controller.addError);
        totalSub = accelerometerEventStream(samplingPeriod: _period).listen((e) {
          controller.add(
            MotionSample(gx: e.x - ux, gy: e.y - uy, gz: e.z - uz, userAcceleration: math.sqrt(ux * ux + uy * uy + uz * uz)),
          );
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
