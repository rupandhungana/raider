# Rupan: ride, navigation and safety

Use this guide to set up the project and build ride recording, navigation and safety features. The app already has code in these areas. Read the linked files first, then extend them instead of making duplicate services or screens.

## Set up your workspace

1. Install Flutter 3.44 or newer and Dart 3.12.2 or newer. The SDK constraint is in [`pubspec.yaml`](../../pubspec.yaml).
2. From the project root, run:

   ```sh
   flutter pub get
   flutter devices
   flutter analyze
   flutter test
   ```

3. Start the app on a simulator with `flutter run -d <device-id>`. Use a real phone for GPS accuracy, crash sensor and background location checks.
4. Read the app setup and architecture notes in [`CLAUDE.md`](../../CLAUDE.md).
5. Review the current ride data and test fakes in [`ride.dart`](../../lib/domain/models/ride.dart), [`ride_recorder.dart`](../../lib/domain/logic/ride_recorder.dart) and [`fakes.dart`](../../test/fakes.dart).
6. Follow [`home_view_model.dart`](../../lib/screens/home/home_view_model.dart) for state and use [`view_model_scope.dart`](../../lib/shared/view_model_scope.dart) to create view models with repositories from [`app_scope.dart`](../../lib/shared/app_scope.dart).
7. Follow the [current UI style](../../README.md#ui-style). Sudip owns the Home screen; use his [Home build steps](sudip.md#build-home-first-with-material-widgets) as the app's first working screen.

The required packages are already listed in [`pubspec.yaml`](../../pubspec.yaml). Check there before adding another package.

## Start after the Home shell works

1. Let Sudip finish the Home screen and basic tab navigation with Material 3 widgets.
2. Confirm that Home opens, Settings can open, and the tab bar switches screens.
3. Use the shared `InsetCard` and `CircleIconButton` widgets for cards and icon controls.
4. Once the Home shell works, build the cockpit first, then navigation, crash alerts and background location.

## Build the ride cockpit

1. Keep ride and GPS point fields in [`domain/models/ride.dart`](../../lib/domain/models/ride.dart). Preserve JSON compatibility because saved rides must still load.
2. Put GPS recording rules in [`domain/logic/ride_recorder.dart`](../../lib/domain/logic/ride_recorder.dart). Keep this logic independent of Flutter widgets.
3. Read location through [`data/services/location_service.dart`](../../lib/data/services/location_service.dart), then pass fixes through [`data/repositories/sensor_repository.dart`](../../lib/data/repositories/sensor_repository.dart) and persist rides through [`data/repositories/ride_repository.dart`](../../lib/data/repositories/ride_repository.dart).
4. Add cockpit state and ride actions to [`screens/cockpit/cockpit_view_model.dart`](../../lib/screens/cockpit/cockpit_view_model.dart). Build or update the display in [`screens/cockpit/cockpit_screen.dart`](../../lib/screens/cockpit/cockpit_screen.dart).
5. Add pause and resume, save and discard, screen wake lock, and speed effects. Keep permission checks and sensor streams out of the screen widget.
6. Add the developer simulation path after real recording works. Keep it behind the existing developer-mode setting and make it use the same ride flow.

Test recorder calculations in [`logic_test.dart`](../../test/logic_test.dart), view-model actions in [`view_models_test.dart`](../../test/view_models_test.dart), and the screen flow in [`app_flow_test.dart`](../../test/app_flow_test.dart). Use fake GPS fixes from [`fakes.dart`](../../test/fakes.dart), rather than real device location in automated tests.

## Build navigation

1. Keep place and route data in [`domain/models/place.dart`](../../lib/domain/models/place.dart) and [`domain/models/nav_route.dart`](../../lib/domain/models/nav_route.dart).
2. Handle Photon search and pasted map links in [`data/services/place_search_service.dart`](../../lib/data/services/place_search_service.dart) and [`domain/logic/map_links.dart`](../../lib/domain/logic/map_links.dart).
3. Request motorcycle routes and route alternatives through [`data/services/routing_service.dart`](../../lib/data/services/routing_service.dart) and [`data/repositories/route_repository.dart`](../../lib/data/repositories/route_repository.dart).
4. Add Fastest and Twisty selection, pin placement, route state and user actions to [`screens/navigate/navigate_view_model.dart`](../../lib/screens/navigate/navigate_view_model.dart). Keep map and search presentation in [`screens/navigate/navigate_screen.dart`](../../lib/screens/navigate/navigate_screen.dart).
5. Keep turn matching and arrival calculations in [`domain/logic/guidance.dart`](../../lib/domain/logic/guidance.dart). Add rerouting behavior in the view model using the existing route repository.
6. Use the existing HTTP mock in [`fakes.dart`](../../test/fakes.dart) to test search and route responses. Add widget coverage to [`app_flow_test.dart`](../../test/app_flow_test.dart).

## Build crash alerts and background location

1. Read motion samples from [`data/services/motion_service.dart`](../../lib/data/services/motion_service.dart). Keep crash thresholds and detection rules in [`domain/logic/crash_detector.dart`](../../lib/domain/logic/crash_detector.dart).
2. Connect detection to the cockpit view model. Show the countdown and rider actions through [`screens/cockpit/crash_alert.dart`](../../lib/screens/cockpit/crash_alert.dart).
3. Test crash detection with fixed sample values in [`logic_test.dart`](../../test/logic_test.dart). Test countdown and cancellation in [`view_models_test.dart`](../../test/view_models_test.dart).
4. Background recording needs platform configuration. Review [`Info.plist`](../../ios/Runner/Info.plist) and [`AndroidManifest.xml`](../../android/app/src/main/AndroidManifest.xml), then follow the current Geolocator instructions for each target OS.
5. Explain the background permission before requesting it. Handle permission denial and app lifecycle changes without silently stopping a ride.
6. Verify locked-screen recording, stopping, resuming and battery use on a physical phone. Simulator tests do not prove background GPS works on a device.

## Finish and hand off

Run `flutter analyze` and `flutter test`. Add your new screen path to the screen tour in [`screen_tour_test.dart`](../../integration_test/screen_tour_test.dart), or give Sudip the exact route to add. Include the device and OS used for manual background-location testing.
