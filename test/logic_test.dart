import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/data/repositories/ride_repository.dart';
import 'package:raider/data/repositories/settings_repository.dart';
import 'package:raider/data/services/local_store.dart';
import 'package:raider/data/services/routing_service.dart';
import 'package:raider/domain/logic/achievements.dart';
import 'package:raider/domain/logic/claims.dart';
import 'package:raider/domain/logic/crash_detector.dart';
import 'package:raider/domain/logic/fuel.dart';
import 'package:raider/domain/logic/geo.dart';
import 'package:raider/domain/logic/guidance.dart';
import 'package:raider/domain/logic/lean_filter.dart';
import 'package:raider/domain/logic/map_links.dart';
import 'package:raider/domain/logic/ride_analysis.dart';
import 'package:raider/domain/logic/ride_recorder.dart';
import 'package:raider/domain/models/app_settings.dart';
import 'package:raider/domain/models/garage.dart';
import 'package:raider/domain/models/nav_route.dart';
import 'package:raider/domain/models/ride.dart';

import 'fakes.dart';

void main() {
  group('geo', () {
    test('haversine measures a kilometre of latitude', () {
      expect(
        haversine(
          const LatLng(27.7, 85.3),
          const LatLng(27.7 + 1 / 111.2, 85.3),
        ),
        closeTo(1000, 5),
      );
    });

    test('bearing points east and south', () {
      expect(
        bearing(const LatLng(27.7, 85.3), const LatLng(27.7, 85.4)),
        closeTo(90, 0.1),
      );
      expect(
        bearing(const LatLng(27.7, 85.3), const LatLng(27.6, 85.3)),
        closeTo(180, 0.1),
      );
    });

    test('Valhalla polylines decode', () {
      const points = [LatLng(27.7172, 85.324), LatLng(27.6727, 85.3253)];
      final decoded = decodePolyline6(encodePolyline6(points));
      expect(decoded.last.latitude, closeTo(27.6727, 1e-6));
      expect(decoded.last.longitude, closeTo(85.3253, 1e-6));
    });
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

    test('shows weak fixes but does not record them', () {
      final r = RideRecorder()
        ..add(fix(0, 27.7))
        ..add(fix(1, 27.7001, accuracy: 50, speed: 10));
      expect(r.gps, GpsState.weak);
      expect(r.speed, 10);
      expect(r.distanceM, 0);
      r.add(fix(2, 27.8, accuracy: 100));
      expect(r.speed, isNull);
    });

    test('records nothing while paused, and resuming does not add the gap', () {
      final r = RideRecorder()..add(fix(0, 27.7, speed: 10));
      r.paused = true;
      r.add(fix(1, 27.701, speed: 10));
      r.paused = false;
      r.add(fix(2, 27.7011, speed: 10));
      expect(r.distanceM, closeTo(11.1, 0.5));
    });

    test('ignores glitches faster than a motorcycle', () {
      final r = RideRecorder()
        ..add(fix(0, 27.7, speed: 10))
        ..add(fix(1, 27.8, speed: 10));
      expect(r.distanceM, 0);
    });

    test('marks the signal lost after five quiet seconds', () {
      final r = RideRecorder()..add(fix(0, 27.7));
      expect(r.checkStale(t0.add(const Duration(seconds: 3))), isFalse);
      expect(r.checkStale(t0.add(const Duration(seconds: 7))), isTrue);
      expect(r.gps, GpsState.lost);
    });
  });

  test(
    'LeanFilter zeroes on the first reading and reads a right lean as positive',
    () {
      final lean = LeanFilter()..add(0, -9.8, 0);
      expect(lean.lean, 0);
      // Phone turned 30° clockwise: gravity swings the other way in the screen plane.
      for (var i = 0; i < 40; i++) {
        lean.add(9.8 * 0.5, -9.8 * 0.866, 0);
      }
      expect(lean.lean, closeTo(30, 0.5));
      expect(formatLean(lean.lean), '30° R');
      lean.calibrate();
      expect(lean.lean, 0);
    },
  );

  group('CrashDetector', () {
    final t0 = DateTime(2026, 10, 22, 8);

    test('ignores a drop at a standstill', () {
      final d = CrashDetector();
      expect(d.motion(userAcceleration: 50, lean: 0, now: t0), isFalse);
    });

    test('flags a hard impact soon after riding, then cools down', () {
      final d = CrashDetector()..speed(10, t0);
      expect(
        d.motion(
          userAcceleration: 5,
          lean: 10,
          now: t0.add(const Duration(seconds: 2)),
        ),
        isFalse,
      );
      expect(
        d.motion(
          userAcceleration: 40,
          lean: 10,
          now: t0.add(const Duration(seconds: 3)),
        ),
        isTrue,
      );
      expect(
        d.motion(
          userAcceleration: 40,
          lean: 10,
          now: t0.add(const Duration(seconds: 4)),
        ),
        isFalse,
      );
    });

    test('flags the bike lying over', () {
      final d = CrashDetector()..speed(10, t0);
      expect(
        d.motion(
          userAcceleration: 0,
          lean: 80,
          now: t0.add(const Duration(seconds: 1)),
        ),
        isFalse,
      );
      expect(
        d.motion(
          userAcceleration: 0,
          lean: 80,
          now: t0.add(const Duration(seconds: 3)),
        ),
        isTrue,
      );
    });
  });

  group('guidance', () {
    final route = NavRoute(
      points: const [
        LatLng(27.70, 85.30),
        LatLng(27.70, 85.31),
        LatLng(27.71, 85.31),
      ],
      durationS: 300,
      instructions: const [
        Instruction(
          offsetM: 0,
          maneuver: Maneuver.depart,
          message: 'Head east',
          point: LatLng(27.70, 85.30),
        ),
        Instruction(
          offsetM: 986,
          maneuver: Maneuver.left,
          message: 'Turn left',
          point: LatLng(27.70, 85.31),
        ),
        Instruction(
          offsetM: 2098,
          maneuver: Maneuver.arrive,
          message: 'Arrive',
          point: LatLng(27.71, 85.31),
        ),
      ],
    );

    test('snaps a position onto the route', () {
      final fix = locate(route, const LatLng(27.7001, 85.305));
      expect(fix.index, 0);
      expect(fix.alongM, closeTo(493, 5));
      expect(fix.offRouteM, closeTo(11, 1));
      expect(fix.bearing, closeTo(90, 0.5));
    });

    test('finds the next turn and the one after', () {
      final next = nextInstruction(route, 500)!;
      expect(next.instruction.maneuver, Maneuver.left);
      expect(next.distanceM, closeTo(486, 1));
      expect(next.then?.maneuver, Maneuver.arrive);
      expect(remainingOn(route, 500), closeTo(route.lengthM - 500, 0.1));
    });

    test('rounds turn distances like a sat-nav', () {
      expect(formatNavDistance(47, Units.metric), (value: '50', unit: 'm'));
      expect(formatNavDistance(1240, Units.metric), (value: '1.2', unit: 'km'));
      expect(formatNavDistance(100, Units.imperial), (
        value: '350',
        unit: 'ft',
      ));
    });
  });

  group('map links', () {
    Future<({String url, String html})?> offline(String _) async => null;

    test('reads a Google Maps place pin', () async {
      final place = await resolveSharedPlace(
        'https://www.google.com/maps/place/Patan+Durbar+Square/@27.67,85.32,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d27.6727!4d85.3253',
        offline,
      );
      expect(place, isA<SharedPoint>());
      place as SharedPoint;
      expect(place.point.latitude, 27.6727);
      expect(place.name, 'Patan Durbar Square');
    });

    test('reads an Apple Maps link, geo: URIs and plain coordinates', () async {
      final apple = await resolveSharedPlace(
        'https://maps.apple.com/?ll=27.7215,85.362&q=Boudha',
        offline,
      );
      expect((apple! as SharedPoint).name, 'Boudha');
      final geo = await resolveSharedPlace('geo:27.71,85.31?q=Thamel', offline);
      expect((geo! as SharedPoint).point, const LatLng(27.71, 85.31));
      final plain = await resolveSharedPlace('27.7, 85.3', offline);
      expect((plain! as SharedPoint).point, const LatLng(27.7, 85.3));
      expect(looksLikeSharedPlace('Patan'), isFalse);
    });

    test('follows a short link to where it lands', () async {
      final place = await resolveSharedPlace(
        'Look https://maps.app.goo.gl/abc',
        (_) async =>
            (url: 'https://www.google.com/maps?q=27.6727,85.3253', html: ''),
      );
      expect((place! as SharedPoint).point, const LatLng(27.6727, 85.3253));
    });
  });

  group('rides', () {
    test('claims each stretch of road once', () {
      final start = DateTime(2026, 10, 1, 8);
      final ride = Ride(
        id: 'a',
        startedAt: start,
        moving: const Duration(minutes: 2),
        distanceKm: 1,
        topKmh: 30,
        maxLeanLeft: 0,
        maxLeanRight: 0,
        route: 'A',
      );
      final once = RideTrack(ride, track(start: start, seconds: 120));
      final twice = [once, RideTrack(ride, track(start: start, seconds: 120))];
      expect(claimedKmOf(twice), claimedKmOf([once]));
      expect(claimedKmOf([once]), closeTo(1, 0.15));
      expect(claimedCellCountOf(twice), claimedCellCountOf([once]));
      expect(
        claimedCellPolygonsOf([once]),
        hasLength(claimedCellCountOf([once])),
      );
      expect(claimedCellPolygonsOf([once]).first, hasLength(4));
      expect(uniqueRouteCountOf(twice), 1);
      expect(topRoutes(twice, RouteRanking.frequent).single.timesRidden, 2);
    });

    test('ranks routes by longest, fastest and most ridden', () {
      final start = DateTime(2026, 10, 1, 8);
      final longPts = track(start: start, seconds: 120, lat: 27.70);
      final fastPts = track(start: start, seconds: 60, lat: 27.75);
      final longRide = Ride(
        id: 'long',
        startedAt: start,
        moving: const Duration(minutes: 10),
        distanceKm: 12,
        topKmh: 55,
        maxLeanLeft: 0,
        maxLeanRight: 0,
        route: 'Long Route',
      );
      final fastOld = Ride(
        id: 'fast-1',
        startedAt: start,
        moving: const Duration(minutes: 4),
        distanceKm: 4,
        topKmh: 80,
        maxLeanLeft: 0,
        maxLeanRight: 0,
        route: 'Fast Route',
      );
      final fastNew = Ride(
        id: 'fast-2',
        startedAt: start.add(const Duration(days: 1)),
        moving: const Duration(minutes: 3),
        distanceKm: 4,
        topKmh: 90,
        maxLeanLeft: 0,
        maxLeanRight: 0,
        route: 'Fast Route',
      );
      final tracks = [
        RideTrack(longRide, longPts),
        RideTrack(fastOld, fastPts),
        RideTrack(fastNew, fastPts),
      ];
      expect(uniqueRouteCountOf(tracks), 2);
      expect(topRoutes(tracks, RouteRanking.longest).first.ride.id, 'long');
      expect(topRoutes(tracks, RouteRanking.fastest).first.ride.id, 'fast-2');
      expect(topRoutes(tracks, RouteRanking.frequent).first.ride.id, 'fast-2');
      expect(topRoutes(tracks, RouteRanking.frequent).first.timesRidden, 2);
    });

    test('achievements count progress', () {
      final rides = RideRepository(MemoryLocalStore());
      addSampleRides(rides);
      final goals = achievements(rides.rides);
      expect(goals.firstWhere((a) => a.id == 'first-ride').unlocked, isTrue);
      expect(goals.firstWhere((a) => a.id == 'km-100').unlocked, isTrue);
      expect(
        goals.firstWhere((a) => a.id == 'ten-rides').progress,
        closeTo(0.7, 1e-9),
      );
    });

    test('fuel economy works between full-tank fills', () {
      final fuel = [
        FuelEntry(
          id: '2',
          date: DateTime(2026, 10, 10),
          litres: 5,
          odometerKm: 1200,
        ),
        FuelEntry(
          id: '1',
          date: DateTime(2026, 10, 1),
          litres: 8,
          odometerKm: 1000,
        ),
      ];
      expect(fuelEconomy(fuel), {'2': 40.0});
      const garage = Garage(lastServiceKm: {ServiceJob.chain: 1000});
      expect(serviceDueInKm(garage, ServiceJob.chain, 1600), -100);
      expect(serviceDueInKm(garage, ServiceJob.oil, 1600), isNull);
    });

    test('analysis finds a stop and splits day from night', () {
      final start = DateTime(2026, 10, 1, 8);
      final first = track(start: start, seconds: 120);
      final stopLat = first.last.lat;
      final points = [
        ...first,
        // Stuck at a chowk for 40 seconds in the middle of the ride.
        for (var i = 1; i <= 40; i++)
          RoutePoint(
            lat: stopLat,
            lon: 85.32,
            time: start.millisecondsSinceEpoch + (120 + i) * 1000,
            speed: 0,
          ),
        ...track(
          start: start.add(const Duration(seconds: 161)),
          seconds: 120,
          lat: stopLat,
        ),
      ];
      final ride = Ride(
        id: 'a',
        startedAt: start,
        moving: const Duration(minutes: 4),
        distanceKm: 2,
        topKmh: 30,
        maxLeanLeft: 0,
        maxLeanRight: 0,
        route: 'A',
      );
      final analysis = analyseRides([ride], (_) => points);
      expect(analysis.rides, hasLength(1));
      expect(analysis.chokepoints.single.seconds, closeTo(39, 1));
      expect(analysis.dayKmh, closeTo(30, 0.1));
      expect(analysis.nightKmh, isNull);
    });
  });

  group('saving', () {
    test('rides and their tracks survive a restart', () {
      final store = MemoryLocalStore();
      addSampleRides(RideRepository(store));
      final reopened = RideRepository(store);
      expect(reopened.rides, hasLength(7));
      expect(reopened.points('sample-0'), isNotEmpty);
      reopened.remove('sample-0');
      expect(RideRepository(store).rides, hasLength(6));
      expect(RideRepository(store).points('sample-0'), isEmpty);
    });

    test('settings survive a restart', () {
      final store = MemoryLocalStore();
      SettingsRepository(store).update(
        (s) => s.copyWith(units: Units.imperial, bikeModel: BikeModel.bullet),
      );
      final settings = SettingsRepository(store).settings;
      expect(settings.units, Units.imperial);
      expect(settings.bikeName, 'Bullet');
    });
  });

  group('settings', () {
    test('round trips every setting through JSON', () {
      const original = AppSettings(
        bikeModel: BikeModel.duke,
        customBikeName: 'Street Duke',
        appearance: Appearance.dark,
        units: Units.imperial,
        speedEffects: false,
        crashDetection: false,
        contactName: 'Sita',
        contactPhone: '+977 9800000000',
        developerMode: true,
      );

      expect(AppSettings.fromJson(original.toJson()), original);
    });

    test('empty and unknown values keep defaults', () {
      expect(AppSettings.fromJson(const {}), const AppSettings());
      expect(
        AppSettings.fromJson(const {
          'bikeModel': 'unknown-bike',
          'appearance': 'unknown-appearance',
          'units': 'unknown-units',
        }),
        const AppSettings(),
      );
    });
  });
}
