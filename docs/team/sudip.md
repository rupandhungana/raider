# Sudip: home, garage, map and settings

Use this guide to set up the project and build Home, Garage, the claimed-road map, Settings and the welcome screen. Ride data comes from shared repositories, while calculations belong in the domain logic files.

## Set up your workspace

1. Install Flutter 3.44 or newer and Dart 3.12.2 or newer. Confirm the SDK constraint in [`pubspec.yaml`](../../pubspec.yaml).
2. From the project root, run:

   ```sh
   flutter pub get
   flutter devices
   flutter analyze
   flutter test
   ```

3. Start the app with `flutter run -d <device-id>`. Check the iPhone-sized layout in the simulator and use a phone for persistence checks.
4. Read the architecture and design rules in [`CLAUDE.md`](../../CLAUDE.md). Use `lib/screens/<feature>/` for a screen and its view model, `lib/domain/logic/` for calculations, and `lib/data/repositories/` for saved app data.
5. Review [`app_settings.dart`](../../lib/domain/models/app_settings.dart), [`garage.dart`](../../lib/domain/models/garage.dart), [`ride_repository.dart`](../../lib/data/repositories/ride_repository.dart) and [`fakes.dart`](../../test/fakes.dart).
6. Follow [`home_screen.dart`](../../lib/screens/home/home_screen.dart) for screen structure and [`home_view_model.dart`](../../lib/screens/home/home_view_model.dart) for state. Use [`view_model_scope.dart`](../../lib/shared/view_model_scope.dart) to create view models with repositories from [`app_scope.dart`](../../lib/shared/app_scope.dart).
7. Follow the [current UI style](../../README.md#ui-style) and use the shared Material widgets.

The app already has data models and repositories for rides, settings and the garage. Extend them instead of creating a second source of saved data.

## Build settings and garage

1. Add or update settings fields in [`domain/models/app_settings.dart`](../../lib/domain/models/app_settings.dart). Keep `toJson` and `fromJson` in sync so saved settings survive an update.
2. Save changes through [`data/repositories/settings_repository.dart`](../../lib/data/repositories/settings_repository.dart). Build controls and state in [`screens/settings/settings_view_model.dart`](../../lib/screens/settings/settings_view_model.dart) and [`screens/settings/settings_screen.dart`](../../lib/screens/settings/settings_screen.dart).
3. Coordinate bike name, crash detection and emergency-contact fields with Rupan before changing shared settings.
4. Keep odometer, service and fuel data in [`domain/models/garage.dart`](../../lib/domain/models/garage.dart) and [`data/repositories/garage_repository.dart`](../../lib/data/repositories/garage_repository.dart).
5. Put fuel economy and service-due calculations in [`domain/logic/fuel.dart`](../../lib/domain/logic/fuel.dart). Keep achievement rules in [`domain/logic/achievements.dart`](../../lib/domain/logic/achievements.dart).
6. Build garage actions in [`screens/garage/garage_view_model.dart`](../../lib/screens/garage/garage_view_model.dart) and display them in [`screens/garage/garage_screen.dart`](../../lib/screens/garage/garage_screen.dart). Include adding and deleting fill-ups.
7. Test serialization, due-service values, fuel economy and all 11 achievements in [`logic_test.dart`](../../test/logic_test.dart). Test screen actions in [`view_models_test.dart`](../../test/view_models_test.dart).

## Build Home first with Material widgets

1. Build the first page with `Scaffold`, `SafeArea` and a scrollable `ListView`. Use `InsetCard` and `CircleIconButton` for shared cards and controls.
2. Create Home state in [`screens/home/home_view_model.dart`](../../lib/screens/home/home_view_model.dart). Read rides through [`ride_repository.dart`](../../lib/data/repositories/ride_repository.dart) and bike settings through [`settings_repository.dart`](../../lib/data/repositories/settings_repository.dart).
3. Build the page in [`screens/home/home_screen.dart`](../../lib/screens/home/home_screen.dart). Use [`BikePicture`](../../lib/shared/widgets/bike_picture.dart) for the bike image, with the rider's bike name and model above it.
4. Add a clear Start Ride button that opens [`cockpit_screen.dart`](../../lib/screens/cockpit/cockpit_screen.dart). Add a normal settings button that opens [`settings_screen.dart`](../../lib/screens/settings/settings_screen.dart).
5. Show total distance, ride count and moving time in simple side-by-side cards. Use the existing formatting helpers in [`format.dart`](../../lib/shared/format.dart).
6. Build a seven-day distance chart from the daily distances exposed by the Home view model. Let the rider tap a day and see that day's distance.
7. Show recent rides below the chart. Each ride should open its detail screen. Show an empty-state card when there are no rides, and show See All when the rider has more rides than the Home list displays.
8. Use the Material `NavigationBar` in `RootShell` for tab navigation. Keep Home, Navigate, History, Garage and Map reachable while the other screens are being built.
9. Run `flutter test test/app_flow_test.dart`. Check the no-rides view and a populated Home view on the iPhone-sized test surface.

## Build the map tab

1. Keep claimed-road and route-ranking calculations in [`domain/logic/claims.dart`](../../lib/domain/logic/claims.dart). The current logic groups track points into roughly 45 m cells and ranks routes by length, speed or ride count.
2. Build map state in [`screens/ride_map/ride_map_view_model.dart`](../../lib/screens/ride_map/ride_map_view_model.dart) and map UI in [`screens/ride_map/ride_map_screen.dart`](../../lib/screens/ride_map/ride_map_screen.dart).
3. Add route highlighting, camera fitting and opening the selected ride detail. Reuse [`shared/widgets/osm_map.dart`](../../lib/shared/widgets/osm_map.dart) for map display.
4. Test claimed distance and route rankings in [`logic_test.dart`](../../test/logic_test.dart). Test map selection and navigation in [`app_flow_test.dart`](../../test/app_flow_test.dart).

## Add the welcome screen and project checks

1. Add the welcome UI under `lib/screens/welcome/`. Add a view model only if the screen needs state beyond its layout.
2. Store whether the rider finished onboarding through the existing settings storage. Update app startup in [`main.dart`](../../lib/main.dart) so first launch opens Welcome and later launches open the normal app.
3. Test first launch and returning launch. Keep the welcome screen out of the regular tab navigation after onboarding.
4. Update [`README.md`](../../README.md) when user-visible features or setup commands change.
5. Extend [`screen_tour_test.dart`](../../integration_test/screen_tour_test.dart) to visit Home, Garage, Map, Settings and Welcome where applicable.

## Finish and hand off

Run `flutter analyze` and `flutter test`. Check that changed settings, garage entries and rides remain after restarting the app. Run the screen tour on a simulator and report any screens that need manual device checks.
