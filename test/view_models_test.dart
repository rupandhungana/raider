import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/data/services/location_service.dart';
import 'package:raider/data/services/motion_service.dart';
import 'package:raider/domain/logic/claims.dart';
import 'package:raider/domain/logic/ride_recorder.dart';
import 'package:raider/domain/models/app_settings.dart';
import 'package:raider/domain/models/garage.dart';
import 'package:raider/domain/models/nav_route.dart';
import 'package:raider/shared/format.dart';
import 'package:raider/screens/cockpit/cockpit_view_model.dart';
import 'package:raider/screens/garage/garage_view_model.dart';
import 'package:raider/screens/history/history_view_model.dart';
import 'package:raider/screens/home/home_view_model.dart';
import 'package:raider/screens/navigate/navigate_view_model.dart';
import 'package:raider/screens/ride_map/ride_map_view_model.dart';

import 'fakes.dart';

void main() {
  group('HomeViewModel', () {
    test('last seven days end today and include yesterday’s ride', () {
      final r = TestApp().repositories;
      final vm = HomeViewModel(rides: r.rides, settings: r.settings);
      final days = vm.lastSevenDays;
      final now = DateTime.now();
      expect(days, hasLength(7));
      expect(days.last.day, DateTime(now.year, now.month, now.day));
      expect(days[5].km, 11.2);
      expect(vm.weekKm, closeTo(11.2 + 18.6 + 5.8, 0.001));
      vm.dispose();
    });

    test('totals cover every ride', () {
      final r = TestApp().repositories;
      final vm = HomeViewModel(rides: r.rides, settings: r.settings);
      expect(vm.rideCount, 7);
      expect(vm.totalKm, closeTo(116.7, 0.001));
      expect(vm.recent, hasLength(HomeViewModel.recentCount));
      vm.dispose();
    });
  });

  test('HistoryViewModel puts the last week first, then groups by month', () {
    final r = TestApp().repositories;
    final vm = HistoryViewModel(rides: r.rides, settings: r.settings);
    expect(vm.groups.first.title, 'This Week');
    expect(vm.groups.first.rides, hasLength(3));
    expect(vm.groups.expand((g) => g.rides), hasLength(7));
    vm.dispose();
  });

  testWidgets(
    'NavigateViewModel finds the rider, searches, routes and plans a trip',
    (tester) async {
      final r = TestApp().repositories;
      final vm = NavigateViewModel(
        places: r.places,
        routes: r.routes,
        sensors: r.sensors,
        settings: r.settings,
      );
      await tester.pump();
      expect(vm.locationState, LocationState.ready);
      expect(vm.here, isNotNull);

      vm.updateQuery('patan');
      await tester.pump(const Duration(milliseconds: 400));
      expect(vm.results.first.name, 'Patan Durbar Square');

      vm.choose(vm.results.first);
      expect(vm.routing, isTrue);
      await tester.pump();
      expect(vm.routing, isFalse);
      expect(vm.route!.instructions, hasLength(4));
      expect(vm.trip!.destinationName, 'Patan Durbar Square');

      vm.clearDestination();
      expect(vm.destination, isNull);
      expect(vm.trip, isNull);
      vm.dispose();
    },
  );

  testWidgets('NavigateViewModel says so when location is off', (tester) async {
    final app = TestApp()..location.access = LocationAccess.denied;
    final r = app.repositories;
    final vm = NavigateViewModel(
      places: r.places,
      routes: r.routes,
      sensors: r.sensors,
      settings: r.settings,
    );
    await tester.pump();
    expect(vm.locationState, LocationState.denied);
    vm.dispose();
  });

  testWidgets(
    'CockpitViewModel records GPS fixes, pauses, and saves the track',
    (tester) async {
      final app = TestApp(withRides: false);
      final r = app.repositories;
      final vm = CockpitViewModel(
        rides: r.rides,
        settings: r.settings,
        sensors: r.sensors,
        routes: r.routes,
        places: r.places,
      );
      await tester.pump();
      final t0 = DateTime.now();
      for (var s = 0; s <= 10; s++) {
        app.location.send(
          Fix(
            point: LatLng(27.70 + s * 0.0001, 85.32),
            time: t0.add(Duration(seconds: s)),
            accuracyM: 5,
            speed: 11,
          ),
        );
      }
      await tester.pump(const Duration(seconds: 3));
      expect(vm.gps, GpsState.good);
      expect(vm.distanceKm, closeTo(0.111, 0.002));
      expect(vm.speedKmh, closeTo(39.6, 0.1));
      expect(vm.elapsed, const Duration(seconds: 3));

      vm.togglePause();
      await tester.pump(const Duration(seconds: 2));
      expect(vm.elapsed, const Duration(seconds: 3));

      final ride = vm.finish();
      expect(r.rides.rides.single.id, ride.id);
      expect(r.rides.points(ride.id), hasLength(11));
      vm.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'CockpitViewModel explains background access and keeps recording after denial',
    (tester) async {
      final app = TestApp(withRides: false)
        ..location.backgroundGranted = false;
      final r = app.repositories;
      final vm = CockpitViewModel(
        rides: r.rides,
        settings: r.settings,
        sensors: r.sensors,
        routes: r.routes,
        places: r.places,
      );
      await tester.pump();

      expect(vm.needsBackgroundAccess, isTrue);
      expect(app.location.requestBackgroundAccessCalls, 0);
      await vm.handleBackgroundAccessAction();
      expect(app.location.requestBackgroundAccessCalls, 1);
      expect(vm.backgroundAccessNeedsSettings, isTrue);
      expect(app.location.hasFixListener, isTrue);

      final start = DateTime.now();
      app.location.send(
        Fix(
          point: const LatLng(27.70, 85.32),
          time: start,
          accuracyM: 5,
          speed: 11,
        ),
      );
      app.location.send(
        Fix(
          point: const LatLng(27.7001, 85.32),
          time: start.add(const Duration(seconds: 1)),
          accuracyM: 5,
          speed: 11,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(vm.distanceKm, greaterThan(0));

      await vm.handleBackgroundAccessAction();
      expect(app.location.openAppSettingsCalls, 1);
      expect(app.location.hasFixListener, isTrue);

      vm.discard();
      vm.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets(
    'CockpitViewModel refreshes location access on resume without ending the ride',
    (tester) async {
      final app = TestApp(withRides: false);
      final r = app.repositories;
      final vm = CockpitViewModel(
        rides: r.rides,
        settings: r.settings,
        sensors: r.sensors,
        routes: r.routes,
        places: r.places,
      );
      await tester.pump();
      expect(app.location.checkAccessCalls, 1);
      expect(app.location.hasFixListener, isTrue);

      app.location.access = LocationAccess.deniedForever;
      await vm.onAppResumed();
      expect(vm.gps, GpsState.denied);
      expect(vm.permanentlyDenied, isTrue);
      expect(app.location.hasFixListener, isFalse);

      app.location.access = LocationAccess.granted;
      await vm.onAppResumed();
      expect(vm.gps, GpsState.searching);
      expect(app.location.hasFixListener, isTrue);
      app.location.send(
        Fix(
          point: const LatLng(27.70, 85.32),
          time: DateTime.now(),
          accuracyM: 5,
          speed: 8,
        ),
      );
      await tester.pump();
      expect(vm.gps, GpsState.good);

      vm.discard();
      vm.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );

  testWidgets('CockpitViewModel shows a crash alert and allows dismissal', (
    tester,
  ) async {
    final app = TestApp(withRides: false);
    final r = app.repositories;
    final vm = CockpitViewModel(
      rides: r.rides,
      settings: r.settings,
      sensors: r.sensors,
      routes: r.routes,
      places: r.places,
    );
    await tester.pump();

    app.location.send(
      Fix(
        point: const LatLng(27.70, 85.32),
        time: DateTime.now(),
        accuracyM: 5,
        speed: 10,
      ),
    );
    await tester.pump();
    app.motion.send(
      MotionSample(
        timestamp: DateTime.now(),
        gx: 0,
        gy: -9.8,
        gz: 0,
        userAcceleration: 40,
      ),
    );
    await tester.pump();
    expect(vm.crashSuspected, isTrue);

    vm.dismissCrash();
    expect(vm.crashSuspected, isFalse);
    vm.discard();
    vm.dispose();
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('CockpitViewModel publishes live lean at 10 Hz', (tester) async {
    final app = TestApp(withRides: false);
    final r = app.repositories;
    final vm = CockpitViewModel(
      rides: r.rides,
      settings: r.settings,
      sensors: r.sensors,
      routes: r.routes,
      places: r.places,
    );
    await tester.pump();

    var notifications = 0;
    vm.addListener(() => notifications++);
    final t0 = DateTime.now();
    MotionSample sample(DateTime timestamp, double gx, double gy) =>
        MotionSample(
          timestamp: timestamp,
          gx: gx,
          gy: gy,
          gz: 0,
          userAcceleration: 0,
        );

    app.motion.send(sample(t0, 0, -9.8));
    await tester.pump();
    expect(notifications, 1);

    app.motion.send(
      sample(t0.add(const Duration(milliseconds: 50)), 9.8 * 0.5, -9.8 * 0.866),
    );
    await tester.pump();
    expect(notifications, 1);

    app.motion.send(
      sample(
        t0.add(const Duration(milliseconds: 100)),
        9.8 * 0.5,
        -9.8 * 0.866,
      ),
    );
    await tester.pump();
    expect(notifications, 2);
    expect(vm.lean, greaterThan(0));

    vm.discard();
    vm.dispose();
  });

  testWidgets(
    'CockpitViewModel simulates a guided ride and announces arrival',
    (tester) async {
      final app = TestApp(withRides: false);
      final r = app.repositories;
      r.settings.update((s) => s.copyWith(developerMode: true));
      final routes = await r.routes.routes(
        const LatLng(27.7172, 85.3240),
        const LatLng(27.6727, 85.3253),
        RouteStyle.fastest,
      );
      final vm = CockpitViewModel(
        rides: r.rides,
        settings: r.settings,
        sensors: r.sensors,
        routes: r.routes,
        places: r.places,
        trip: Trip(
          destinationName: 'Patan Durbar Square',
          destination: const LatLng(27.6727, 85.3253),
          route: routes.first,
          style: RouteStyle.fastest,
        ),
      );
      await tester.pump();
      vm.toggleSimulation();
      await tester.pump(const Duration(seconds: 2));
      expect(vm.upcoming?.instruction.message, 'Turn left onto Ring Road');
      expect(vm.remainingM, lessThan(routes.first.lengthM));
      // 5.6 km at 45 km/h is about seven and a half minutes.
      await tester.pump(const Duration(minutes: 8));
      expect(vm.arrived, isTrue);
      vm.finish();
      expect(r.rides.rides.single.route, 'To Patan Durbar Square');
      vm.dispose();
      await tester.pump(const Duration(seconds: 1));
    },
  );

  test('GarageViewModel keeps the odometer, service and fuel', () {
    final r = TestApp().repositories;
    final vm = GarageViewModel(
      garage: r.garage,
      rides: r.rides,
      settings: r.settings,
    );
    expect(vm.odometerKm, closeTo(116.7, 0.001));
    expect(vm.setOdometer('12,000'), isTrue);
    expect(vm.odometerKm, 12000);
    vm.markServiced(ServiceJob.oil);
    expect(vm.services.first.dueInKm, 3000);
    expect(vm.addFuel('6', '900'), isTrue);
    expect(vm.addFuel('nope', ''), isFalse);
    expect(vm.fuel.single.cost, 900);
    expect(vm.unlockedCount, greaterThan(0));
    vm.dispose();
  });

  test('RideMapViewModel claims the roads ridden and ranks the routes', () {
    final r = TestApp().repositories;
    final vm = RideMapViewModel(rides: r.rides, settings: r.settings);
    expect(vm.tracks, hasLength(7));
    expect(vm.claimedKm, greaterThan(100));
    expect(vm.claimedCellCount, greaterThan(2000));
    expect(vm.claimedCellPolygons, hasLength(vm.claimedCellCount));
    expect(vm.uniqueRouteCount, greaterThan(0));
    expect(vm.top.first.ride.route, 'Ring Road');

    vm.setRanking(RouteRanking.fastest);
    expect(vm.ranking, RouteRanking.fastest);
    vm.setRanking(RouteRanking.frequent);
    expect(vm.ranking, RouteRanking.frequent);

    final initialRev = vm.focusRevision;
    vm.select('sample-3');
    expect(vm.focus, vm.lines['sample-3']);
    expect(vm.selectedRide?.id, 'sample-3');
    expect(vm.focusRevision, initialRev + 1);

    expect(vm.showClaimGrid, isFalse);
    vm.toggleClaimGrid();
    expect(vm.showClaimGrid, isTrue);

    vm.clearSelection();
    expect(vm.selected, isNull);
    expect(vm.selectedRide, isNull);
    expect(vm.focusRevision, initialRev + 2);
    vm.dispose();
  });

  group('format', () {
    test('converts units', () {
      expect(formatDistance(10, Units.metric), '10.0');
      expect(formatDistance(10, Units.imperial), '6.2');
      expect(formatSpeed(100, Units.imperial), '62');
      expect(formatWholeDistance(12480, Units.metric), '12,480');
      expect(formatTravelTime(3900), '1 h 5 min');
    });

    test('formats clocks and dates', () {
      expect(formatClock(const Duration(minutes: 24, seconds: 18)), '24:18');
      expect(
        formatClock(const Duration(hours: 1, minutes: 4, seconds: 22)),
        '1:04:22',
      );
      final now = DateTime(2026, 10, 22, 12);
      expect(
        formatRideDate(DateTime(2026, 10, 21, 18, 24), now: now),
        'Yesterday, 6:24 PM',
      );
      expect(
        formatRideDate(DateTime(2026, 10, 18, 9), now: now),
        'Sun, 18 Oct',
      );
    });
  });
}
