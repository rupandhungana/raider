import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/screens/cockpit/crash_alert.dart';
import 'package:raider/shared/theme.dart';

void main() {
  const launcher = MethodChannel('plugins.flutter.io/url_launcher');
  final launchedUris = <Uri>[];
  var launchSucceeds = true;

  setUp(() {
    launchedUris.clear();
    launchSucceeds = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async {
          final arguments = call.arguments as Map<Object?, Object?>;
          launchedUris.add(Uri.parse(arguments['url']! as String));
          return launchSucceeds;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, null);
  });

  test('builds an SMS to the saved number with the ride location', () {
    final uri = CrashAlert.smsUri(
      contactPhone: ' +977 9800000000 ',
      position: const LatLng(27.7, 85.32),
    );

    expect(uri.scheme, 'sms');
    expect(uri.path, '+9779800000000');
    expect(
      uri.queryParameters['body'],
      contains('https://maps.google.com/?q=27.700000,85.320000'),
    );
    expect(uri.queryParameters['body'], startsWith('Raider crash alert:'));
  });

  testWidgets('the alert can be dismissed before the countdown opens Messages', (
    tester,
  ) async {
    var dismissed = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CrashAlert(
          contactName: 'Emergency',
          contactPhone: '+9779800000000',
          position: const LatLng(27.7, 85.32),
          onDismiss: () => dismissed = true,
        ),
      ),
    );

    await tester.tap(find.text('I’m OK'));
    await tester.pump();
    expect(dismissed, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 31));
    expect(launchedUris, isEmpty);
  });

  testWidgets('the countdown opens a location-filled SMS for the saved contact', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CrashAlert(
          contactName: 'Emergency',
          contactPhone: '+9779800000000',
          position: const LatLng(27.7, 85.32),
          onDismiss: () {},
          now: tester.binding.clock.now,
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 30));
    await tester.pump();

    expect(launchedUris, hasLength(1));
    expect(launchedUris.single.scheme, 'sms');
    expect(launchedUris.single.path, '+9779800000000');
    expect(
      launchedUris.single.queryParameters['body'],
      contains('27.700000,85.320000'),
    );
  });

  testWidgets('the call action opens the saved emergency contact number', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CrashAlert(
          contactName: 'Emergency',
          contactPhone: '+9779800000000',
          position: null,
          onDismiss: () {},
        ),
      ),
    );

    await tester.tap(find.text('Call Emergency'));
    await tester.pump();

    expect(launchedUris, hasLength(1));
    expect(launchedUris.single.scheme, 'tel');
    expect(launchedUris.single.path, '+9779800000000');
  });

  testWidgets('shows when the phone app cannot be opened', (tester) async {
    launchSucceeds = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CrashAlert(
          contactName: 'Emergency',
          contactPhone: '+9779800000000',
          position: null,
          onDismiss: () {},
        ),
      ),
    );

    await tester.tap(find.text('Call Emergency'));
    await tester.pump();

    expect(find.text('Could not open the phone app.'), findsOneWidget);
  });
}
