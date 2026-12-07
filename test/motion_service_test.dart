import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:raider/data/services/motion_service.dart';
import 'package:sensors_plus/sensors_plus.dart';

void main() {
  group('MotionSampleSynchronizer', () {
    final t0 = DateTime(2026, 10, 22, 8);

    test('subtracts matching user acceleration from total acceleration', () {
      final synchronizer = MotionSampleSynchronizer();

      expect(
        synchronizer.addAccelerometer(AccelerometerEvent(1, -8, 0.5, t0)),
        isNull,
      );
      final sample = synchronizer.addUserAccelerometer(
        UserAccelerometerEvent(
          0.2,
          -0.5,
          0.1,
          t0.add(const Duration(milliseconds: 5)),
        ),
      );

      expect(sample, isNotNull);
      expect(sample!.timestamp, t0);
      expect(sample.gx, closeTo(0.8, 0.001));
      expect(sample.gy, closeTo(-7.5, 0.001));
      expect(sample.gz, closeTo(0.4, 0.001));
      expect(sample.userAcceleration, closeTo(math.sqrt(0.3), 0.001));
    });

    test('drops stale unmatched events instead of reusing them', () {
      final synchronizer = MotionSampleSynchronizer();

      expect(
        synchronizer.addAccelerometer(AccelerometerEvent(1, 2, 3, t0)),
        isNull,
      );
      expect(
        synchronizer.addUserAccelerometer(
          UserAccelerometerEvent(
            0.1,
            0.2,
            0.3,
            t0.add(const Duration(milliseconds: 100)),
          ),
        ),
        isNull,
      );

      final timestamp = t0.add(const Duration(milliseconds: 101));
      final sample = synchronizer.addAccelerometer(
        AccelerometerEvent(1, 2, 3, timestamp),
      );

      expect(sample, isNotNull);
      expect(sample!.timestamp, timestamp);
    });
  });
}
