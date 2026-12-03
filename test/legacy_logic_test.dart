import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/domain/logic/garage_logic.dart';
import 'package:raider/domain/logic/map_logic.dart';
import 'package:raider/domain/logic/ride_recorder.dart';
import 'package:raider/domain/models/garage_models.dart';

void main() {
  test('claiming repeat points produces one 45 m cell', () {
    const points = <({double lat, double lon})>[
      (lat: 27.7172, lon: 85.3240),
      (lat: 27.7172, lon: 85.3240),
    ];
    expect(claimUniqueCells(points).length, 1);
  });

  test('neighbouring fuel entries can recompute economy', () {
    final entries = [
      FuelFillUp(id: 'a', at: DateTime(2026), odometerKm: 1000, litres: 10),
      FuelFillUp(
        id: 'b',
        at: DateTime(2026, 1, 2),
        odometerKm: 1200,
        litres: 10,
      ),
      FuelFillUp(
        id: 'c',
        at: DateTime(2026, 1, 3),
        odometerKm: 1400,
        litres: 10,
      ),
    ];
    expect(calculateFuelEconomy(entries), 20);

    entries.removeAt(1);
    expect(calculateFuelEconomy(entries), 40);
  });

  test('achievement unlocks use explicit thresholds', () {
    final achievements = evaluateAchievements(
      rideCount: 5,
      distanceKm: 55,
      highestAverageKmh: 42,
      claimedCellCount: 12,
      fuelFillUpCount: 3,
    );
    expect(achievements.where((a) => a.unlocked).length, 6);
  });

  test('routes rank longest, fastest, and most ridden', () {
    final routes = [
      MapRoute(
        id: 'a',
        name: 'A',
        distanceKm: 10,
        averageKmh: 20,
        rideCount: 4,
        points: const [],
      ),
      MapRoute(
        id: 'b',
        name: 'B',
        distanceKm: 20,
        averageKmh: 15,
        rideCount: 2,
        points: const [],
      ),
      MapRoute(
        id: 'c',
        name: 'C',
        distanceKm: 8,
        averageKmh: 40,
        rideCount: 7,
        points: const [],
      ),
    ];
    expect(rankRoutes(routes, 'longest').first.id, 'b');
    expect(rankRoutes(routes, 'fastest').first.id, 'c');
    expect(rankRoutes(routes, 'ridden').first.id, 'c');
  });

  group('RideRecorder', () {
    final t0 = DateTime(2026, 10, 22, 8);
    Fix fix(int s, double lat, {double accuracy = 5, double? speed}) => Fix(
      point: LatLng(lat, 85.32),
      time: t0.add(Duration(seconds: s)),
      accuracyM: accuracy,
      speed: speed,
    );

    test('adds distance and moving time between good fixes', () {
      final r = RideRecorder();
      for (var s = 0; s <= 10; s++) {
        r.add(fix(s, 27.7 + s * 0.0001, speed: 11));
      }
      expect(r.distanceM, closeTo(111.3, 1));
      expect(r.moving, const Duration(seconds: 10));
      expect(r.topSpeed, 11);
      expect(r.points, hasLength(11));
      expect(r.gps, GpsState.good);
    });

    test(
      'shows weak fixes but does not record them, then recovers on good fix',
      () {
        final r = RideRecorder()
          ..add(fix(0, 27.7, speed: 5))
          ..add(fix(1, 27.7001, accuracy: 50, speed: 10));
        expect(r.gps, GpsState.weak);
        expect(r.speed, 10);
        expect(r.position, const LatLng(27.7001, 85.32));
        expect(r.distanceM, 0);
        expect(r.moving, Duration.zero);
        expect(r.topSpeed, 5);
        expect(r.points, hasLength(1));

        r.add(fix(2, 27.8, accuracy: 100, speed: 15));
        expect(r.gps, GpsState.weak);
        expect(r.speed, isNull);
        expect(r.position, const LatLng(27.7001, 85.32));

        r.add(fix(3, 27.7002, accuracy: 8, speed: 11));
        expect(r.gps, GpsState.good);
        expect(r.speed, 11);
        expect(r.points, hasLength(2));
      },
    );

    test('records nothing while paused, and resuming does not add the gap', () {
      final r = RideRecorder()..add(fix(0, 27.7, speed: 10));
      r.paused = true;
      r.add(fix(1, 27.7001, speed: 25));
      expect(r.speed, 25);
      expect(r.position, const LatLng(27.7001, 85.32));
      expect(r.distanceM, 0);
      expect(r.moving, Duration.zero);
      expect(r.topSpeed, 10);
      expect(r.points, hasLength(1));

      r.paused = false;
      r.add(fix(2, 27.7002, speed: 12));
      expect(r.distanceM, closeTo(11.1, 0.5));
      expect(r.moving, const Duration(seconds: 1));
      expect(r.topSpeed, 12);
      expect(r.points, hasLength(2));
    });

    test(
      'ignores glitches faster than a motorcycle without corrupting top speed or track',
      () {
        final r = RideRecorder()
          ..add(fix(0, 27.7, speed: 10))
          ..add(fix(1, 27.8));
        expect(r.distanceM, 0);
        expect(r.topSpeed, 10);
        expect(r.points, hasLength(1));

        r.add(fix(2, 27.7001, speed: 10));
        expect(r.distanceM, closeTo(11.1, 0.5));
        expect(r.points, hasLength(2));
      },
    );

    test('ignores duplicate or out-of-order fix timestamps', () {
      final r = RideRecorder()
        ..add(fix(2, 27.7, speed: 10))
        ..add(fix(2, 27.701, speed: 15))
        ..add(fix(1, 27.702, speed: 20));
      expect(r.distanceM, 0);
      expect(r.points, hasLength(1));
      expect(r.topSpeed, 10);
    });

    test(
      'marks the signal lost after five quiet seconds and recovers on next fix',
      () {
        final r = RideRecorder();
        expect(r.checkStale(t0), isFalse);
        r.add(fix(0, 27.7, speed: 10));
        expect(r.checkStale(t0.add(const Duration(seconds: 5))), isFalse);
        expect(r.checkStale(t0.add(const Duration(seconds: 7))), isTrue);
        expect(r.gps, GpsState.lost);
        expect(r.speed, isNull);
        expect(r.checkStale(t0.add(const Duration(seconds: 9))), isFalse);

        r.add(fix(10, 27.7001, speed: 12));
        expect(r.gps, GpsState.good);
        expect(r.speed, 12);
      },
    );
  });
}
