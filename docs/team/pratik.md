# Pratik: history, reports and sharing

Use this guide to set up the project and build ride history, analysis, PDF output, ride sharing and the chokepoint map. The ride storage and analysis logic already exist. Reuse those sources so the report, map and exported files show the same numbers.

## Set up your workspace

1. Install Flutter 3.44 or newer and Dart 3.12.2 or newer. Confirm the constraint in [`pubspec.yaml`](../../pubspec.yaml).
2. From the project root, run:

   ```sh
   flutter pub get
   flutter devices
   flutter analyze
   flutter test
   ```

3. Start the app with `flutter run -d <device-id>`. A simulator is enough for screens and share-flow tests; test PDF and image sharing on a device too.
4. Read the folder map in [`CLAUDE.md`](../../CLAUDE.md). Screen code belongs in `lib/screens/<feature>/`, shared UI belongs in `lib/shared/`, and reusable calculations belong in `lib/domain/logic/`.
5. Review [`ride.dart`](../../lib/domain/models/ride.dart), [`ride_repository.dart`](../../lib/data/repositories/ride_repository.dart), [`ride_analysis.dart`](../../lib/domain/logic/ride_analysis.dart) and [`fakes.dart`](../../test/fakes.dart) before adding another data path.
6. Follow [`history_screen.dart`](../../lib/screens/history/history_screen.dart) for screen structure and [`history_view_model.dart`](../../lib/screens/history/history_view_model.dart) for state. Use [`view_model_scope.dart`](../../lib/shared/view_model_scope.dart) to create view models with repositories from [`app_scope.dart`](../../lib/shared/app_scope.dart).
7. Follow the [current UI style](../../README.md#ui-style). Use the shared Material widgets for cards and icon buttons, and the Material `NavigationBar` for tab navigation.

The required PDF, image and sharing packages are listed in [`pubspec.yaml`](../../pubspec.yaml). Check the existing dependencies before adding one.

## Build history and ride reports

1. Use [`data/repositories/ride_repository.dart`](../../lib/data/repositories/ride_repository.dart) to read ride summaries and track points. Do not copy track data into a second store.
2. Build weekly grouping, totals, empty state and ride-detail navigation in [`screens/history/history_view_model.dart`](../../lib/screens/history/history_view_model.dart) and [`screens/history/history_screen.dart`](../../lib/screens/history/history_screen.dart).
3. Use [`domain/logic/ride_analysis.dart`](../../lib/domain/logic/ride_analysis.dart) for day and night speed, speed by start time, exclusions, stops and chokepoints. Add or fix pure calculations there before changing report widgets.
4. Build report state in [`screens/history/report_view_model.dart`](../../lib/screens/history/report_view_model.dart) and report layout in [`screens/history/report_screen.dart`](../../lib/screens/history/report_screen.dart).
5. Reuse the report data for reverse-geocoded place names. Keep network calls in the existing data services, not in the report widget.
6. Add tests for grouping, empty history and report values in [`view_models_test.dart`](../../test/view_models_test.dart) and [`logic_test.dart`](../../test/logic_test.dart).

## Build the PDF and ride-share images

1. Build the A4 report in [`screens/history/report_pdf.dart`](../../lib/screens/history/report_pdf.dart). Use the same analysis result as the on-screen report.
2. Add the summary cards, time bands, chokepoint table, speed histogram and ride log. Check that long tables and rides with missing data still produce a valid PDF.
3. Build the three share formats in [`screens/share/share_ride_view_model.dart`](../../lib/screens/share/share_ride_view_model.dart) and [`screens/share/share_ride_screen.dart`](../../lib/screens/share/share_ride_screen.dart).
4. Keep the five layouts, six backgrounds and painter code in [`screens/share/share_card.dart`](../../lib/screens/share/share_card.dart). Export at three times the display dimensions.
5. Test painter output dimensions and export actions. Test the share sheet on an iPhone or Android phone because a widget test cannot verify the platform sheet.

## Build the chokepoint map

1. Start from the `Chokepoint` results and timestamps in [`domain/logic/ride_analysis.dart`](../../lib/domain/logic/ride_analysis.dart). Keep the time-lost calculation in the logic layer.
2. Add a dedicated map feature under `lib/screens/chokepoints/` if it does not exist. Put screen state in `chokepoints_view_model.dart` and the map UI in `chokepoints_screen.dart`.
3. Use [`shared/widgets/osm_map.dart`](../../lib/shared/widgets/osm_map.dart) for the map. Show each chokepoint’s lost time and filter using the timestamps returned by the analysis.
4. Add marker clustering only if the visible marker count makes individual markers hard to read.
5. Test hour filtering and marker data with fixed sample rides. Keep the existing claimed-road map in [`screens/ride_map/`](../../lib/screens/ride_map/) separate from the chokepoint view.

## Finish and hand off

Run `flutter analyze` and `flutter test`. Add report and share paths to [`app_flow_test.dart`](../../test/app_flow_test.dart) or the screen tour in [`screen_tour_test.dart`](../../integration_test/screen_tour_test.dart). Give Sudip the exact navigation path for any new map screen.
