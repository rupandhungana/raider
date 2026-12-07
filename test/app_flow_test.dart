import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raider/data/services/location_service.dart';
import 'package:raider/data/services/local_store.dart';
import 'package:raider/main.dart';

import 'fakes.dart';

/// Walks the same paths as the Figma prototype, on an iPhone 14-sized screen.
void main() {
  Future<TestApp> launch(WidgetTester tester, {bool withRides = true}) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final app = TestApp(withRides: withRides);
    await tester.pumpWidget(RaiderApp(repositories: app.repositories));
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('Home shows the bike, stats and recent rides', (tester) async {
    await launch(tester);
    expect(find.text('MT-15'), findsOneWidget);
    expect(find.text('Start Ride'), findsOneWidget);
    expect(find.text('Last 7 Days'), findsOneWidget);
    expect(find.text('Recent Rides'), findsOneWidget);
  });

  testWidgets('A new rider sees empty states', (tester) async {
    await launch(tester, withRides: false);
    expect(find.text('Rides you record will appear here.'), findsOneWidget);
    await tester.tap(find.text('Map').last);
    await tester.pumpAndSettle();
    expect(find.text('No Roads Claimed Yet'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
  });

  testWidgets('Tabs switch screens and See All opens History', (tester) async {
    await launch(tester);
    await tester.tap(find.text('See All'));
    await tester.pumpAndSettle();
    expect(find.text('This Week'.toUpperCase()), findsOneWidget);

    await tester.tap(find.text('Garage').last);
    await tester.pumpAndSettle();
    expect(find.text('Odometer'), findsOneWidget);
    expect(find.text('Engine oil'), findsOneWidget);
  });

  testWidgets(
    'Navigate searches a place, shows the route and closes the trip',
    (tester) async {
      await launch(tester);
      await tester.tap(find.text('Navigate').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'patan');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Patan Durbar Square').last);
      await tester.pumpAndSettle();
      expect(find.text('21 min'), findsOneWidget);
      expect(find.text('Start Ride'), findsOneWidget);

      await tester.tap(find.byTooltip('Close trip'));
      await tester.pumpAndSettle();
      expect(find.text('Start Ride'), findsNothing);
    },
  );

  testWidgets('Tapping a ride opens its details, and Back returns', (
    tester,
  ) async {
    await launch(tester);
    final recentRide = find.textContaining('Yesterday').first;
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(recentRide);
    await tester.pumpAndSettle();
    expect(find.text('Speed'), findsOneWidget);
    expect(find.text('Max lean left'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Recent Rides'), findsOneWidget);
  });

  testWidgets('A ride runs, ends, and lands on its summary', (tester) async {
    await launch(tester);
    await tester.tap(find.text('Start Ride'));
    // The cockpit animates continuously, so it never "settles": wait out the transition instead.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('km/h'), findsWidgets);
    expect(find.text('Waiting for GPS'), findsOneWidget);
    expect(find.text('Crash detection on'), findsNothing);
    expect(find.byType(Card), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('End Ride'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Free ride'), findsOneWidget);
  });

  testWidgets(
    'Background access is explained before requesting and denial keeps the ride active',
    (tester) async {
      final app = await launch(tester, withRides: false);
      app.location.backgroundGranted = false;
      await tester.tap(find.text('Start Ride'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        find.textContaining('Recording continues while the app is open.'),
        findsOneWidget,
      );
      expect(app.location.requestBackgroundAccessCalls, 0);

      await tester.tap(find.text('Allow'));
      await tester.pump();
      expect(app.location.requestBackgroundAccessCalls, 1);
      expect(find.text('Settings'), findsOneWidget);
      expect(app.location.hasFixListener, isTrue);

      await tester.tap(find.text('Settings'));
      await tester.pump();
      expect(app.location.openAppSettingsCalls, 1);
      expect(app.location.hasFixListener, isTrue);
      // Flush the 3D viewer's deferred setup before widget-test teardown.
      await tester.pump(const Duration(milliseconds: 1));
    },
  );

  testWidgets(
    'The cockpit rechecks location permissions when the app resumes',
    (tester) async {
      final app = await launch(tester, withRides: false);
      await tester.tap(find.text('Start Ride'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      final checksBeforeResume = app.location.checkAccessCalls;

      void pauseApp() {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      }

      void resumeApp() {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      }

      app.location.access = LocationAccess.deniedForever;
      pauseApp();
      await tester.pump();
      resumeApp();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(app.location.checkAccessCalls, greaterThan(checksBeforeResume));
      expect(app.location.hasFixListener, isFalse);
      expect(find.text('End Ride'), findsOneWidget);

      app.location.access = LocationAccess.granted;
      pauseApp();
      await tester.pump();
      resumeApp();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(app.location.hasFixListener, isTrue);
    },
  );

  testWidgets('Changing units in Settings updates the app', (tester) async {
    await launch(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Units'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mph, mi'));
    await tester.pumpAndSettle();
    expect(find.text('mph, mi'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    expect(find.text('mi'), findsWidgets);
    expect(find.text('km'), findsNothing);
  });

  testWidgets('Dark appearance applies to the whole app', (tester) async {
    await launch(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Settings').first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('Map appearance can be chosen independently', (tester) async {
    final app = await launch(tester);
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Map appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark').last);
    await tester.pumpAndSettle();

    expect(app.repositories.settings.settings.mapAppearance.name, 'dark');
    expect(find.text('Map appearance'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
  });

  testWidgets(
    'Map tab shows claimed cells, ranks routes, highlights, and opens ride detail',
    (tester) async {
      await launch(tester);
      await tester.tap(find.text('Map').last);
      await tester.pumpAndSettle();

      expect(find.text('45 m cells'), findsOneWidget);
      expect(find.text('Unique routes'), findsOneWidget);
      expect(find.text('Longest'), findsOneWidget);
      expect(find.text('Fastest'), findsOneWidget);
      expect(find.text('Most ridden'), findsOneWidget);

      await tester.tap(find.byTooltip('Toggle 45 m grid'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fastest'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Most ridden'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Longest'));
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ring Road').first);
      await tester.pumpAndSettle();
      expect(find.text('Details'), findsOneWidget);
      expect(find.bySemanticsLabel('Show all roads'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, 300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Details'));
      await tester.pumpAndSettle();
      expect(find.text('Max lean left'), findsOneWidget);
    },
  );

  testWidgets('First launch shows welcome splash, saves bike, and opens Home on return', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final store = MemoryLocalStore();
    final firstLaunch = TestApp(store: store, withRides: false);
    await tester.pumpWidget(RaiderApp(repositories: firstLaunch.repositories));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Raider'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Bullet'));
    await tester.pumpAndSettle();
    expect(find.text('Royal Enfield · 350 cc'), findsOneWidget);
    expect(firstLaunch.repositories.settings.settings.bikeModel.name, 'bullet');
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Raider'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Bullet'), findsOneWidget);
    expect(find.text('Start Ride'), findsOneWidget);
    await tester.tap(find.text('Garage').last);
    await tester.pumpAndSettle();
    expect(find.text('Bullet · Royal Enfield · 350 cc'), findsOneWidget);
    await tester.tap(find.text('Home').last);
    await tester.pumpAndSettle();

    // Returning launch with the same persisted store skips Welcome.
    final returningLaunch = TestApp(store: store, withRides: false);
    await tester.pumpWidget(RaiderApp(repositories: returningLaunch.repositories));
    await tester.pumpAndSettle();

    expect(find.text('Welcome to Raider'), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Bullet'), findsOneWidget);
  });
}
