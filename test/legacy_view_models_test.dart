import 'package:flutter_test/flutter_test.dart';
import 'package:raider/data/services/location_service.dart';
import 'package:raider/domain/logic/ride_analysis.dart';
import 'package:raider/domain/models/app_settings.dart';
import 'package:raider/domain/models/ride.dart';
import 'package:raider/screens/chokepoints/chokepoints_view_model.dart';
import 'package:raider/screens/cockpit/cockpit_view_model.dart';
import 'package:raider/screens/history/history_view_model.dart';
import 'package:raider/screens/history/report_view_model.dart';
import 'package:raider/screens/navigate/navigate_view_model.dart';
import 'package:raider/screens/share/share_card.dart';
import 'package:raider/screens/share/share_ride_view_model.dart';

import 'fakes.dart';

List<RoutePoint> _trackWithStop({
  required DateTime start,
  required double stopLat,
  double stopLon = 85.32,
  int stopSeconds = 30,
}) {
  const mPerDeg = 111320.0;
  const moveSpeed = 30 / 3.6;
  final points = <RoutePoint>[];
  var lat = stopLat - 60 * moveSpeed / mPerDeg;
  for (var i = 0; i <= 60; i++) {
    points.add(
      RoutePoint(
        lat: lat,
        lon: stopLon,
        time: start.millisecondsSinceEpoch + i * 1000,
        speed: moveSpeed,
      ),
    );
    lat += moveSpeed / mPerDeg;
  }
  for (var i = 1; i <= stopSeconds + 1; i++) {
    points.add(
      RoutePoint(
        lat: stopLat,
        lon: stopLon,
        time: start.millisecondsSinceEpoch + (60 + i) * 1000,
        speed: 0,
      ),
    );
  }
  final resumeOffset = 60 + stopSeconds + 2;
  lat = stopLat + moveSpeed / mPerDeg;
  for (var i = 0; i <= 60; i++) {
    points.add(
      RoutePoint(
        lat: lat,
        lon: stopLon,
        time: start.millisecondsSinceEpoch + (resumeOffset + i) * 1000,
        speed: moveSpeed,
      ),
    );
    lat += moveSpeed / mPerDeg;
  }
  return points;
}

Ride _ride(
  String id,
  DateTime startedAt, {
  Duration moving = const Duration(minutes: 10),
  double distanceKm = 5,
  double topKmh = 45,
  String route = 'Test route',
}) => Ride(
  id: id,
  startedAt: startedAt,
  moving: moving,
  distanceKm: distanceKm,
  topKmh: topKmh,
  maxLeanLeft: 18,
  maxLeanRight: 21,
  route: route,
  bikeName: 'MT-15',
);

void main() {
  group('HistoryViewModel', () {
    test('handles empty ride history', () {
      final app = TestApp(withRides: false);
      final vm = HistoryViewModel(
        rides: app.repositories.rides,
        settings: app.repositories.settings,
        clock: () => DateTime(2026, 10, 15, 12),
      );
      addTearDown(vm.dispose);

      expect(vm.rides, isEmpty);
      expect(vm.groups, isEmpty);
      expect(vm.totalKm, 0);
      expect(vm.movingTime, Duration.zero);
      expect(vm.averageKmh, 0);
      expect(vm.topKmh, 0);
      expect(vm.longest, isNull);
    });

    test(
      'groups rides by week, earlier in month, month, and prior year with totals',
      () {
        final app = TestApp(withRides: false);
        final rides = app.repositories.rides;
        final clockNow = DateTime(2026, 10, 15, 12);

        final r1 = _ride(
          'r1',
          DateTime(2026, 10, 15, 9),
          distanceKm: 10,
          topKmh: 60,
          moving: const Duration(minutes: 20),
        );
        final r2 = _ride(
          'r2',
          DateTime(2026, 10, 9, 18),
          distanceKm: 5,
          topKmh: 40,
          moving: const Duration(minutes: 10),
        );
        final r3 = _ride(
          'r3',
          DateTime(2026, 10, 2, 8),
          distanceKm: 15,
          topKmh: 55,
          moving: const Duration(minutes: 30),
        );
        final r4 = _ride(
          'r4',
          DateTime(2026, 9, 20, 7),
          distanceKm: 20,
          topKmh: 72,
          moving: const Duration(minutes: 30),
        );
        final r5 = _ride(
          'r5',
          DateTime(2025, 12, 10, 16),
          distanceKm: 10,
          topKmh: 50,
          moving: const Duration(minutes: 30),
        );

        for (final r in [r1, r2, r3, r4, r5]) {
          rides.add(r, track(start: r.startedAt, seconds: 120));
        }

        final vm = HistoryViewModel(
          rides: rides,
          settings: app.repositories.settings,
          clock: () => clockNow,
        );
        addTearDown(vm.dispose);

        expect(vm.groups.map((g) => g.title), [
          'This Week',
          'Earlier in October',
          'September',
          'December 2025',
        ]);
        expect(vm.groups.map((g) => g.rides.map((r) => r.id).toList()), [
          ['r1', 'r2'],
          ['r3'],
          ['r4'],
          ['r5'],
        ]);

        expect(vm.totalKm, closeTo(60, 1e-9));
        expect(vm.movingTime, const Duration(minutes: 120));
        expect(vm.averageKmh, closeTo(30, 1e-9));
        expect(vm.topKmh, 72);
        expect(vm.longest?.id, 'r4');

        app.settings.update((s) => s.copyWith(units: Units.imperial));
        expect(vm.units, Units.imperial);
      },
    );
  });

  group('ReportViewModel', () {
    test('reports empty analysis when no valid rides exist', () async {
      final app = TestApp(withRides: false);
      final vm = ReportViewModel(
        rides: app.repositories.rides,
        settings: app.repositories.settings,
        places: app.repositories.places,
      );
      addTearDown(vm.dispose);

      await pumpEventQueue();

      expect(vm.analysis, isNotNull);
      expect(vm.analysis!.rides, isEmpty);
      expect(vm.analysis!.chokepoints, isEmpty);
    });

    test(
      'computes report values, resolves chokepoint place names, and builds PDF bytes',
      () async {
        final app = TestApp(withRides: false);
        final morning = DateTime(2026, 10, 1, 8, 0);
        final night = DateTime(2026, 10, 1, 19, 0);
        final shortStart = DateTime(2026, 10, 1, 10, 0);

        app.repositories.rides.add(
          _ride(
            'day',
            morning,
            distanceKm: 10,
            moving: const Duration(minutes: 20),
          ),
          _trackWithStop(start: morning, stopLat: 27.7100, stopSeconds: 35),
        );
        app.repositories.rides.add(
          _ride(
            'night',
            night,
            distanceKm: 12,
            moving: const Duration(minutes: 20),
          ),
          track(start: night, seconds: 120),
        );
        app.repositories.rides.add(
          _ride(
            'short',
            shortStart,
            distanceKm: 0.2,
            moving: const Duration(minutes: 2),
          ),
          track(start: shortStart, seconds: 120),
        );

        final vm = ReportViewModel(
          rides: app.repositories.rides,
          settings: app.repositories.settings,
          places: app.repositories.places,
        );
        addTearDown(vm.dispose);

        await pumpEventQueue();

        final analysis = vm.analysis!;
        expect(analysis.rides, hasLength(2));
        expect(analysis.excluded, hasLength(1));
        expect(analysis.totalKm, closeTo(22, 1e-9));
        expect(analysis.dayKmh, closeTo(30, 0.1));
        expect(analysis.nightKmh, closeTo(36, 0.1));
        expect(analysis.chokepoints, hasLength(1));
        expect(analysis.chokepoints.single.seconds, closeTo(35, 1));
        expect(analysis.chokepoints.single.name, contains('Thamel'));

        final pdfBytes = await vm.pdf();
        expect(pdfBytes.length, greaterThan(100));
        expect(pdfBytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
      },
    );
  });

  group('ShareRideViewModel', () {
    test('updates format, template, background, photo, and captions', () {
      final app = TestApp(withRides: true);
      final vm = ShareRideViewModel(
        rideId: 'sample-0',
        summary: 'Evening ride on MT-15',
        rides: app.repositories.rides,
        settings: app.repositories.settings,
      );
      addTearDown(vm.dispose);

      expect(vm.ride?.id, 'sample-0');
      expect(vm.points, isNotEmpty);
      expect(vm.format, ShareFormat.story);
      expect(vm.template, ShareTemplate.route);
      expect(vm.background, ShareBackground.dark);
      expect(vm.caption, contains('Stories'));

      vm.setFormat(ShareFormat.post);
      expect(vm.format, ShareFormat.post);
      expect(vm.caption, contains('posts'));

      vm.setTemplate(ShareTemplate.lean);
      expect(vm.template, ShareTemplate.lean);

      vm.setBackground(ShareBackground.clear);
      expect(vm.caption, contains('Transparent background'));

      vm.setPhoto('/tmp/ride.jpg');
      expect(vm.photoPath, '/tmp/ride.jpg');
      expect(vm.background, ShareBackground.photo);

      vm.busy = true;
      expect(vm.busy, isTrue);
    });
  });

  group('ChokepointsViewModel', () {
    test(
      'filters chokepoint markers and lost time by band and hour for sample rides',
      () async {
        final app = TestApp(withRides: false);
        final morning1 = DateTime(2026, 10, 1, 8, 10);
        final morning2 = DateTime(2026, 10, 1, 8, 35);
        final evening = DateTime(2026, 10, 1, 17, 15);

        // Shared chowk (within 150 m) hit at 8 AM (30s) and 5 PM (50s).
        app.repositories.rides.add(
          _ride('m1', morning1, distanceKm: 4),
          _trackWithStop(start: morning1, stopLat: 27.7100, stopSeconds: 30),
        );
        app.repositories.rides.add(
          _ride('e1', evening, distanceKm: 4),
          _trackWithStop(start: evening, stopLat: 27.7104, stopSeconds: 50),
        );
        // Separate chowk (>1 km away) hit at 8 AM (20s).
        app.repositories.rides.add(
          _ride('m2', morning2, distanceKm: 4),
          _trackWithStop(start: morning2, stopLat: 27.7200, stopSeconds: 20),
        );

        final vm = ChokepointsViewModel(
          rides: app.repositories.rides,
          places: app.repositories.places,
        );
        addTearDown(vm.dispose);

        await pumpEventQueue();

        expect(vm.loading, isFalse);
        expect(vm.allChokepoints, hasLength(2));
        expect(vm.chokepoints, hasLength(2));
        expect(vm.totalLostSeconds, closeTo(100, 1));
        expect(vm.totalStops, 3);
        expect(vm.activeHours, [8, 17]);
        expect(vm.chokepoints.first.name, contains('Thamel'));

        // Select the top chokepoint and filter to Morning (6-10 AM).
        vm.select(vm.chokepoints.first);
        expect(vm.selected?.count, 2);

        vm.setTimeFilter(ChokepointTimeFilter.morning);
        expect(vm.chokepoints, hasLength(2));
        expect(vm.totalLostSeconds, closeTo(50, 1));
        expect(vm.totalStops, 2);
        expect(vm.selected?.seconds, closeTo(30, 1));

        // Filter to specific hour 17 (5 PM): only the evening stop remains.
        vm.setHour(17);
        expect(vm.chokepoints, hasLength(1));
        expect(vm.totalLostSeconds, closeTo(50, 1));
        expect(vm.selected?.seconds, closeTo(50, 1));

        // Filter to an hour with no stops: marker list and selection clear.
        vm.setHour(23);
        expect(vm.chokepoints, isEmpty);
        expect(vm.selected, isNull);
        expect(vm.totalLostSeconds, 0);

        expect(() => vm.setHour(24), throwsRangeError);

        vm.clearFilters();
        expect(vm.chokepoints, hasLength(2));
        expect(vm.totalLostSeconds, closeTo(100, 1));
      },
    );
  });

  group('Location and CockpitViewModel', () {
    testWidgets(
      'NavigateViewModel explains before requesting and routes to Settings when denied',
      (tester) async {
        final app = TestApp()
          ..location.checkedAccess = LocationAccess.denied
          ..location.access = LocationAccess.granted;
        final r = app.repositories;
        final vm = NavigateViewModel(
          places: r.places,
          routes: r.routes,
          sensors: r.sensors,
          settings: r.settings,
        );
        await tester.pump();
        expect(vm.locationState, LocationState.denied);
        expect(vm.needsLocationRationale, isTrue);
        expect(app.location.ensureAccessCalls, 0);

        await vm.requestLocationAccess();
        await tester.pump();
        expect(app.location.ensureAccessCalls, 1);
        expect(vm.locationState, LocationState.ready);
        expect(vm.needsLocationRationale, isFalse);
        expect(vm.here, isNotNull);
        vm.dispose();
      },
    );

    testWidgets(
      'NavigateViewModel distinguishes permanently denied and services off for Settings',
      (tester) async {
        final deniedApp = TestApp()
          ..location.access = LocationAccess.deniedForever;
        final deniedVm = NavigateViewModel(
          places: deniedApp.repositories.places,
          routes: deniedApp.repositories.routes,
          sensors: deniedApp.repositories.sensors,
          settings: deniedApp.repositories.settings,
        );
        await tester.pump();
        expect(deniedVm.locationState, LocationState.denied);
        expect(deniedVm.needsLocationRationale, isFalse);
        expect(deniedVm.permanentlyDenied, isTrue);
        await deniedVm.openLocationSettings();
        expect(deniedApp.location.openAppSettingsCalls, 1);
        deniedVm.dispose();

        final offApp = TestApp()..location.access = LocationAccess.off;
        final offVm = NavigateViewModel(
          places: offApp.repositories.places,
          routes: offApp.repositories.routes,
          sensors: offApp.repositories.sensors,
          settings: offApp.repositories.settings,
        );
        await tester.pump();
        expect(offVm.locationState, LocationState.off);
        await offVm.openLocationSettings();
        expect(offApp.location.openLocationSettingsCalls, 1);
        offVm.dispose();
      },
    );

    testWidgets(
      'CockpitViewModel starts and stops GPS and motion subscriptions cleanly',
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
        expect(app.location.hasFixListener, isTrue);
        expect(app.motion.hasSampleListener, isTrue);

        final first = vm.finish();
        final second = vm.finish();
        expect(second.id, first.id);
        expect(r.rides.rides, hasLength(1));
        await tester.pump();
        expect(app.location.hasFixListener, isFalse);
        expect(app.motion.hasSampleListener, isFalse);

        vm.dispose();
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets(
      'CockpitViewModel explains location before requesting and cleans up on early discard',
      (tester) async {
        final app = TestApp(withRides: false)
          ..location.checkedAccess = LocationAccess.denied
          ..location.access = LocationAccess.granted;
        final r = app.repositories;
        final vm = CockpitViewModel(
          rides: r.rides,
          settings: r.settings,
          sensors: r.sensors,
          routes: r.routes,
          places: r.places,
        );
        await tester.pump();
        expect(vm.needsLocationRationale, isTrue);
        expect(app.location.ensureAccessCalls, 0);
        expect(app.location.hasFixListener, isFalse);
        expect(app.motion.hasSampleListener, isTrue);

        await vm.requestLocationAccess();
        await vm.requestLocationAccess();
        await tester.pump();
        expect(app.location.ensureAccessCalls, 1);
        expect(vm.needsLocationRationale, isFalse);
        expect(app.location.hasFixListener, isTrue);

        vm.discard();
        await tester.pump();
        expect(app.location.hasFixListener, isFalse);
        expect(app.motion.hasSampleListener, isFalse);
        expect(r.rides.rides, isEmpty);

        vm.dispose();
        await tester.pump(const Duration(seconds: 1));
      },
    );

    testWidgets('CockpitViewModel does not start GPS after early dispose', (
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
      vm.dispose();
      await tester.pump();
      expect(app.location.hasFixListener, isFalse);
      expect(app.motion.hasSampleListener, isFalse);
    });
  });
}
