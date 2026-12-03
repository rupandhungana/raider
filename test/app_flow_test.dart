import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raider/domain/models/ride.dart';
import 'package:raider/screens/chokepoints/chokepoints_screen.dart';
import 'package:raider/screens/chokepoints/chokepoints_view_model.dart';
import 'package:raider/screens/history/history_screen.dart';
import 'package:raider/screens/history/history_view_model.dart';
import 'package:raider/screens/history/report_screen.dart';
import 'package:raider/screens/history/report_view_model.dart';
import 'package:raider/screens/share/share_card.dart';
import 'package:raider/screens/share/share_ride_screen.dart';
import 'package:raider/screens/share/share_ride_view_model.dart';
import 'package:raider/shared/format.dart';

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
    points.add(RoutePoint(lat: lat, lon: stopLon, time: start.millisecondsSinceEpoch + i * 1000, speed: moveSpeed));
    lat += moveSpeed / mPerDeg;
  }
  for (var i = 1; i <= stopSeconds + 1; i++) {
    points.add(
      RoutePoint(lat: stopLat, lon: stopLon, time: start.millisecondsSinceEpoch + (60 + i) * 1000, speed: 0),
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

void main() {
  group('History, Report, Chokepoints, and Share flows', () {
    testWidgets('empty history shows empty state and hides report button', (tester) async {
      final app = TestApp(withRides: false);
      final vm = HistoryViewModel(
        rides: app.repositories.rides,
        settings: app.repositories.settings,
      );
      addTearDown(vm.dispose);

      await tester.pumpWidget(MaterialApp(home: HistoryView(viewModel: vm)));

      expect(find.text('History'), findsOneWidget);
      expect(find.text('No Rides Yet'), findsOneWidget);
      expect(find.byIcon(Icons.description_outlined), findsNothing);
    });

    testWidgets('navigates History -> Ride Report -> Chokepoints Map and filters by time', (tester) async {
      final app = TestApp(withRides: false);
      final now = DateTime(2026, 10, 15, 12);
      final morning = DateTime(2026, 10, 14, 8, 10);
      final evening = DateTime(2026, 10, 13, 17, 15);

      app.repositories.rides.add(
        Ride(
          id: 'r-morning',
          startedAt: morning,
          moving: const Duration(minutes: 15),
          distanceKm: 7.5,
          topKmh: 52,
          maxLeanLeft: 18,
          maxLeanRight: 20,
          route: 'Thimi to Baneshwar',
          bikeName: 'MT-15',
        ),
        _trackWithStop(start: morning, stopLat: 27.7100, stopSeconds: 30),
      );
      app.repositories.rides.add(
        Ride(
          id: 'r-evening',
          startedAt: evening,
          moving: const Duration(minutes: 20),
          distanceKm: 9.0,
          topKmh: 48,
          maxLeanLeft: 15,
          maxLeanRight: 17,
          route: 'Patan to Kalanki',
          bikeName: 'MT-15',
        ),
        _trackWithStop(start: evening, stopLat: 27.7200, stopSeconds: 45),
      );

      final historyVm = HistoryViewModel(
        rides: app.repositories.rides,
        settings: app.repositories.settings,
        clock: () => now,
      );
      addTearDown(historyVm.dispose);

      ReportViewModel? reportVm;
      ChokepointsViewModel? chokepointsVm;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (rootContext) => HistoryView(
              viewModel: historyVm,
              onOpenReport: () {
                reportVm = ReportViewModel(
                  rides: app.repositories.rides,
                  settings: app.repositories.settings,
                  places: app.repositories.places,
                );
                Navigator.of(rootContext).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (reportContext) => ReportView(
                      viewModel: reportVm!,
                      onOpenChokepoints: () {
                        chokepointsVm = ChokepointsViewModel(
                          rides: app.repositories.rides,
                          places: app.repositories.places,
                        );
                        Navigator.of(reportContext).push(
                          MaterialPageRoute<void>(
                            fullscreenDialog: true,
                            builder: (_) => ChokepointsView(viewModel: chokepointsVm!),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      addTearDown(() {
        reportVm?.dispose();
        chokepointsVm?.dispose();
      });

      expect(find.text('This Week'), findsOneWidget);
      expect(find.text('Thimi to Baneshwar'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.description_outlined));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      expect(find.text('Ride Report'), findsOneWidget);
      expect(find.text('Day and Night'), findsOneWidget);
      expect(find.text('Speed by Start Time'), findsOneWidget);

      await tester.ensureVisible(find.text('View on Chokepoint Map'));
      await tester.tap(find.text('View on Chokepoint Map'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();

      expect(find.text('Chokepoints'), findsOneWidget);
      expect(find.text('2 spots · ${formatSeconds(chokepointsVm!.totalLostSeconds)}'), findsOneWidget);

      await tester.tap(find.text('Morning'));
      await tester.pump();
      expect(chokepointsVm!.chokepoints, hasLength(1));
      expect(find.text('1 spot · ${formatSeconds(chokepointsVm!.totalLostSeconds)}'), findsOneWidget);

      await tester.tap(find.text('Evening'));
      await tester.pump();
      expect(chokepointsVm!.chokepoints, hasLength(1));
      expect(find.text('1 spot · ${formatSeconds(chokepointsVm!.totalLostSeconds)}'), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.pump();
      expect(chokepointsVm!.chokepoints, hasLength(2));
      expect(find.text('2 spots · ${formatSeconds(chokepointsVm!.totalLostSeconds)}'), findsOneWidget);

      // Close ChokepointsView -> back on ReportView -> close -> back on HistoryView.
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.text('Ride Report'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('opens ShareRideView, switches shapes/layouts/backgrounds, and closes', (tester) async {
      final app = TestApp(withRides: true);
      final shareVm = ShareRideViewModel(
        rideId: 'sample-0',
        summary: 'Thimi to Baneshwar on MT-15',
        rides: app.repositories.rides,
        settings: app.repositories.settings,
      );
      addTearDown(shareVm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      fullscreenDialog: true,
                      builder: (_) => ShareRideView(viewModel: shareVm),
                    ),
                  ),
                  child: const Text('Open Share'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Share'));
      await tester.pumpAndSettle();

      expect(find.text('Share Ride'), findsOneWidget);
      expect(tester.getSize(find.byType(ShareCard)), ShareFormat.story.size);

      await tester.tap(find.text('Square'));
      await tester.pump();
      expect(tester.getSize(find.byType(ShareCard)), ShareFormat.square.size);

      await tester.tap(find.text('Lean'));
      await tester.pump();
      expect(shareVm.template, ShareTemplate.lean);

      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(find.textContaining('Transparent background'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Open Share'), findsOneWidget);
    });
  });
}
