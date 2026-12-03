import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/domain/logic/ride_analysis.dart';
import 'package:raider/domain/models/app_settings.dart';
import 'package:raider/domain/models/ride.dart';
import 'package:raider/screens/history/report_pdf.dart';
import 'package:raider/screens/history/report_screen.dart';
import 'package:raider/screens/history/report_view_model.dart';
import 'package:raider/screens/share/share_card.dart';
import 'package:raider/screens/share/share_ride_screen.dart';
import 'package:raider/screens/share/share_ride_view_model.dart';

import 'fakes.dart';

Ride _ride(
  String id,
  DateTime startedAt, {
  Duration moving = const Duration(minutes: 15),
  double distanceKm = 8.5,
  double topKmh = 54,
  int maxLeanLeft = 22,
  int maxLeanRight = 25,
  String route = 'Thimi to Baneshwar',
  String bikeName = 'MT-15',
}) => Ride(
  id: id,
  startedAt: startedAt,
  moving: moving,
  distanceKm: distanceKm,
  topKmh: topKmh,
  maxLeanLeft: maxLeanLeft,
  maxLeanRight: maxLeanRight,
  route: route,
  bikeName: bikeName,
);

void main() {
  group('buildRideReport PDF', () {
    test(
      'produces a valid PDF for empty analysis and rides with missing data',
      () async {
        final emptyAnalysis = RideAnalysis(
          rides: const [],
          excluded: const [],
          bands: const [
            TimeBand('Late night', '12 to 6 AM', 0, null),
            TimeBand('Morning', '6 to 10 AM', 0, null),
            TimeBand('Midday', '10 AM to 4 PM', 0, null),
            TimeBand('Evening', '4 to 8 PM', 0, null),
            TimeBand('Night', '8 PM to 12 AM', 0, null),
          ],
          chokepoints: const [],
          crawls: const [],
          histogram: List<double>.filled(12, 0),
        );

        final emptyBytes = await buildRideReport(
          emptyAnalysis,
          units: Units.metric,
          bike: '',
          now: DateTime(2026, 12, 3),
        );
        expect(emptyBytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
        expect(String.fromCharCodes(emptyBytes), contains('%%EOF'));

        // Single ride with zero moving time, zero distance, and no GPS/lean samples.
        final sparseRide = _ride(
          'sparse',
          DateTime(2026, 12, 1, 9, 0),
          moving: Duration.zero,
          distanceKm: 0,
          topKmh: 0,
          maxLeanLeft: 0,
          maxLeanRight: 0,
          route: '',
          bikeName: '',
        );
        final sparseAnalysis = RideAnalysis(
          rides: [
            RideStats(
              ride: sparseRide,
              points: const [],
              night: false,
              stops: const [],
              crawls: const [],
              hardBrakes: 0,
              hardLaunches: 0,
            ),
          ],
          excluded: [ExcludedRide(sparseRide, 'No GPS points')],
          bands: emptyAnalysis.bands,
          chokepoints: const [],
          crawls: const [],
          histogram: List<double>.filled(12, 0),
        );

        final sparseBytes = await buildRideReport(
          sparseAnalysis,
          units: Units.imperial,
          bike: '',
          now: DateTime(2026, 12, 3),
        );
        expect(sparseBytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
        expect(String.fromCharCodes(sparseBytes), contains('%%EOF'));
      },
    );

    test(
      'paginates long ride logs and chokepoint tables across multiple pages',
      () async {
        final base = DateTime(2026, 10, 1, 8, 0);
        final rides = [
          for (var i = 0; i < 120; i++)
            RideStats(
              ride: _ride(
                'r-$i',
                base.add(Duration(hours: i * 5)),
                distanceKm: 6.4 + (i % 10),
                topKmh: 48 + (i % 25).toDouble(),
              ),
              points: const [],
              night: i.isOdd,
              stops: i % 10 == 0
                  ? [
                      Stop(
                        LatLng(27.70 + i * 0.001, 85.32),
                        25,
                        base.add(Duration(hours: i * 5)),
                      ),
                    ]
                  : const [],
              crawls: const [],
              hardBrakes: i % 3,
              hardLaunches: i % 4,
            ),
        ];

        final manyTimes = [
          for (var i = 0; i < 18; i++) base.add(Duration(minutes: i * 20)),
        ];
        final chokepoints = [
          for (var i = 0; i < 5; i++)
            Chokepoint(LatLng(27.70 + i * 0.01, 85.32), (i + 1) * 45, manyTimes)
              ..name = 'Intersection $i',
        ];

        final analysis = RideAnalysis(
          rides: rides,
          excluded: [
            for (var i = 0; i < 6; i++)
              ExcludedRide(
                _ride('ex-$i', base.add(Duration(days: i))),
                'Under 0.5 km (test)',
              ),
          ],
          bands: const [
            TimeBand('Late night', '12 to 6 AM', 10, 38),
            TimeBand('Morning', '6 to 10 AM', 30, 26),
            TimeBand('Midday', '10 AM to 4 PM', 30, 31),
            TimeBand('Evening', '4 to 8 PM', 30, 21),
            TimeBand('Night', '8 PM to 12 AM', 20, 35),
          ],
          chokepoints: chokepoints,
          crawls: [Stop(const LatLng(27.71, 85.32), 75, base)],
          histogram: [120, 240, 480, 600, 420, 180, 60, 0, 0, 0, 0, 0],
        );

        final bytes = await buildRideReport(
          analysis,
          units: Units.metric,
          bike: 'MT-15',
          now: DateTime(2026, 12, 3),
        );
        final raw = String.fromCharCodes(bytes);
        expect(bytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
        expect(raw, contains('%%EOF'));
        expect(
          RegExp(r'/Type\s*/Page\b').allMatches(raw).length,
          greaterThan(1),
        );
      },
    );
  });

  group('ShareCard painter and dimensions', () {
    final start = DateTime(2026, 10, 1, 8, 15);
    final ride = _ride('share-1', start, distanceKm: 14.2, topKmh: 62);
    final points = track(start: start, seconds: 120);

    for (final format in ShareFormat.values) {
      testWidgets(
        'renders ${format.label} at ${format.size} and exports 3x pixels',
        (tester) async {
          tester.view.physicalSize = const Size(1080, 1920);
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: RepaintBoundary(
                    key: boundaryKey,
                    child: ShareCard(
                      ride: ride,
                      points: points,
                      units: Units.metric,
                      bikeModel: BikeModel.duke,
                      format: format,
                      template: ShareTemplate.route,
                      background: ShareBackground.dark,
                    ),
                  ),
                ),
              ),
            ),
          );

          expect(tester.getSize(find.byType(ShareCard)), format.size);

          await tester.runAsync(() async {
            final boundary = tester.renderObject<RenderRepaintBoundary>(
              find.byKey(boundaryKey),
            );
            final image = await boundary.toImage(pixelRatio: 3);
            expect(image.width, (format.size.width * 3).round());
            expect(image.height, (format.size.height * 3).round());
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            expect(data, isNotNull);
            expect(data!.lengthInBytes, greaterThan(0));
            image.dispose();
          });
        },
      );
    }

    testWidgets('renders non-map templates and all background styles', (
      tester,
    ) async {
      for (final template in [
        ShareTemplate.route,
        ShareTemplate.stats,
        ShareTemplate.speed,
        ShareTemplate.lean,
      ]) {
        for (final background in ShareBackground.values) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: ShareCard(
                    ride: ride,
                    points: points,
                    units: Units.metric,
                    bikeModel: BikeModel.duke,
                    format: ShareFormat.square,
                    template: template,
                    background: background,
                  ),
                ),
              ),
            ),
          );
          expect(find.text('RAIDER'), findsOneWidget);
        }
      }

      // Map template with fewer than 2 GPS points uses the placeholder block without OsmMap.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ShareCard(
                ride: ride,
                points: const [],
                units: Units.metric,
                bikeModel: BikeModel.duke,
                format: ShareFormat.post,
                template: ShareTemplate.map,
                background: ShareBackground.light,
              ),
            ),
          ),
        ),
      );
      expect(find.text('RAIDER'), findsOneWidget);
    });
  });

  group('Export actions', () {
    late Directory tempDir;
    final shareCalls = <MethodCall>[];

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('raider_export_test_');
      shareCalls.clear();

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async =>
                call.method == 'getTemporaryDirectory' ? tempDir.path : null,
          );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/share'),
            (call) async {
              shareCalls.add(call);
              return 'dev.fluttercommunity.plus/share/unavailable';
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.fluttercommunity.plus/share'),
            null,
          );
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    testWidgets(
      'ShareRideView switches options and exports 3x PNG file on Share tap',
      (tester) async {
        final app = TestApp(withRides: true);
        final vm = ShareRideViewModel(
          rideId: 'sample-0',
          summary: 'Evening ride on MT-15',
          rides: app.repositories.rides,
          settings: app.repositories.settings,
        );
        addTearDown(vm.dispose);

        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(
            home: ListenableBuilder(
              listenable: vm,
              builder: (context, _) => ShareRideView(viewModel: vm),
            ),
          ),
        );

        await tester.tap(find.text('Post'));
        await tester.pump();
        expect(vm.format, ShareFormat.post);
        expect(tester.getSize(find.byType(ShareCard)), ShareFormat.post.size);

        await tester.tap(find.text('Speed'));
        await tester.pump();
        expect(vm.template, ShareTemplate.speed);

        await tester.tap(find.text('Cyber'));
        await tester.pump();
        expect(vm.background, ShareBackground.cyber);
        await tester.scrollUntilVisible(find.text('Share'), 200);
        await tester.tap(find.text('Share'));
        await tester.pump();
        for (var i = 0; i < 20 && vm.busy; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        expect(vm.busy, isFalse);
        expect(find.text('Preparing…'), findsNothing);

        final exported = File('${tempDir.path}/raider-ride-sample-0.png');
        expect(exported.existsSync(), isTrue);
        expect(exported.readAsBytesSync().sublist(0, 4), [
          0x89,
          0x50,
          0x4E,
          0x47,
        ]);
        expect(shareCalls, isNotEmpty);
      },
    );

    testWidgets(
      'ReportView displays report data and exports PDF file on Share PDF Report tap',
      (tester) async {
        final app = TestApp(withRides: true);
        final vm = ReportViewModel(
          rides: app.repositories.rides,
          settings: app.repositories.settings,
          places: app.repositories.places,
        );
        addTearDown(vm.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: ListenableBuilder(
              listenable: vm,
              builder: (context, _) => ReportView(viewModel: vm),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();

        expect(find.text('Ride Report'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('DAY AND NIGHT'), 200);
        expect(find.text('DAY AND NIGHT'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('SPEED BY START TIME'), 200);
        expect(find.text('SPEED BY START TIME'), findsOneWidget);

        await tester.scrollUntilVisible(find.text('Share PDF Report'), 200);
        await tester.tap(find.text('Share PDF Report'));
        await tester.pump();
        for (var i = 0; i < 20 && find.text('Preparing…').evaluate().isNotEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump();
        }
        expect(find.text('Preparing…'), findsNothing);

        final pdfFiles = tempDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.pdf'))
            .toList();
        expect(pdfFiles, hasLength(1));
        expect(pdfFiles.single.readAsBytesSync().sublist(0, 4), [
          0x25,
          0x50,
          0x44,
          0x46,
        ]);
        expect(shareCalls, isNotEmpty);
      },
    );
  });
}
