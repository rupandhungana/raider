import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:raider/main.dart';

import '../test/fakes.dart';

/// Visits every screen on a real simulator or phone, pausing on each so it can
/// be seen (or screenshotted). GPS, search and routing are faked, so it runs
/// anywhere; map tiles are real. Run with:
///   `flutter test integration_test/screen_tour_test.dart -d DEVICE_ID`
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Screen tour', (tester) async {
    Future<void> show(String name) async {
      await tester.pump(const Duration(milliseconds: 700));
      // Give map tiles time to arrive.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      debugPrint('TOUR: $name');
      await tester.pump(const Duration(seconds: 3));
    }

    Future<void> tapLabel(String label) async {
      final semanticFinder = find.bySemanticsLabel(label);
      if (semanticFinder.evaluate().isNotEmpty) {
        await tester.tap(semanticFinder.first);
      } else {
        final tooltipFinder = find.byTooltip(label);
        final finder = tooltipFinder.evaluate().isNotEmpty ? tooltipFinder : find.text(label);
        await tester.tap(finder.first);
      }
      await tester.pump();
    }

    final app = TestApp(welcomeSeen: false);
    app.repositories.settings.update((s) => s.copyWith(developerMode: true));
    await tester.pumpWidget(RaiderApp(repositories: app.repositories));
    await show('welcome');
    await tester.tap(find.text('Get Started'));
    await show('home');

    await tapLabel('Navigate');
    await show('navigate');
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    await tester.enterText(find.byType(EditableText), 'patan');
    await tester.pump(const Duration(seconds: 1));
    await show('navigate-search');
    await tester.tap(find.text('Patan Durbar Square').last);
    await show('navigate-route');
    await tester.tap(find.text('Start Ride').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Simulate'));
    await tester.pump(const Duration(seconds: 6));
    await show('guided-ride');
    await tester.tap(find.text('End Ride'));
    await show('guided-ride-summary');
    await tapLabel('Back');
    await tester.pump(const Duration(milliseconds: 700));

    await tapLabel('History');
    await show('history');
    await tester.tap(find.textContaining('Yesterday').first);
    await show('ride-detail');
    await tapLabel('Share');
    await show('share-card');
    await tapLabel('Close');
    await tester.pump(const Duration(milliseconds: 700));
    await tapLabel('Back');
    await tester.pump(const Duration(milliseconds: 700));
    await tapLabel('Ride report');
    await show('ride-report');
    await tapLabel('Close');
    await tester.pump(const Duration(milliseconds: 700));

    await tapLabel('Garage');
    await show('garage');
    await tapLabel('Map');
    await show('map');
    await tapLabel('Toggle 45 m grid');
    await show('map-grid');
    await tapLabel('Fastest');
    await show('map-fastest');

    await tapLabel('Home');
    await tester.tap(find.text('Start Ride'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Simulate'));
    await tester.pump(const Duration(seconds: 6));
    await show('cockpit');
    await tester.tap(find.text('End Ride'));
    await show('ride-summary');
    await tapLabel('Back');
    await tester.pump(const Duration(milliseconds: 700));

    await tapLabel('Settings');
    await show('settings');
  });
}
