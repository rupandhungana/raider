# Raider (Flutter): project context

Raider is a motorcycle ride app for Kathmandu riders. It is a **school project**: Rupan's college
(Patan College) class project, being moved from an existing Expo/React Native app to Flutter.
This folder is the Flutter version. The project brief to the teacher: rider safety and road
intelligence for Nepal (SOS crash alert, junction/traffic timing, honest travel times, ride history).

## Where things came from

- **Original app (Expo / React Native, works on Rupan's iPhone):** `~/Coding/raider`. It has the real
  GPS recording, lean sensor, 3D MT-15 bike, OpenStreetMap tiles, Valhalla routing and a share
  extension. Read it for behaviour when porting a feature (e.g. `src/hooks/use-ride-recorder.ts`,
  `src/screens/ride-cockpit.tsx`, `src/utils/routing.ts`, `src/theme.ts`).
- **Figma design (visual reference):** https://www.figma.com/design/nTLvhHMPatIOoGmwiZ7h1r
  ("Raider · iOS", in the college Figma team). 7 screens at iPhone 14 size (390 x 844) in light and
  dark, a prototype with 62 links, an "iOS System Colors" variable collection with Light/Dark modes,
  11 SwiftUI-named text styles, and components (tab bar, buttons, toggle, icons). The Flutter app
  uses Material 3 rather than reproducing the iOS controls.
  An older version lives in the personal team: https://www.figma.com/design/7Rnl5TxZT9SxTc9Dtz9EGI
- Figma MCP note: the college account seat shows **View**, which blocks importing library components
  (Apple's "iOS and iPadOS 27" kit). Plain node edits work. SF Pro is not installed, so the Figma
  file uses Inter.

## Run

```sh
flutter pub get
flutter run -d 1F29BDE6-0042-43C0-A457-DDB40E740C93   # iPhone 17e simulator (same 390x844 screen as iPhone 14)
flutter run -d 00008120-00063DDC2290201E              # Rupan's iPhone 14 Pro Max (free Apple Personal Team, re-sign weekly)
flutter analyze                                       # must stay at "No issues found!"
flutter test                                          # 43 unit, view model and widget tests, must pass
flutter test integration_test/screen_tour_test.dart -d <device-id>   # visits every screen, prints "TOUR: <name>"
flutter run --release -d 00008120-00063DDC2290201E    # install on the iPhone (a debug build crashes when opened from the home screen)
```

To screenshot every screen without touching the desktop, run the tour and call
`xcrun simctl io <sim-id> screenshot <file>` whenever a `TOUR:` line appears.

Toolchain: Flutter 3.44, Dart 3.12, iOS deployment target **15.0**.

## Architecture (follow it)

Layered MVVM, per the Flutter team's `flutter-apply-architecture-best-practices` skill (installed in
`.claude/skills/` with three other official Flutter skills: responsive layout, fix layout issues,
widget tests). Read the relevant skill before changing structure, layout or tests.

```
lib/
  main.dart                     opens FileLocalStore, builds Repositories and MaterialApp
  domain/models/                Ride + RoutePoint, Place, NavRoute/Instruction/Trip, Garage, AppSettings (toJson/fromJson)
  domain/logic/                 pure Dart, unit tested: geo, ride_recorder (GPS pipeline), lean_filter,
                                crash_detector, guidance (snap to route, next turn), claims, achievements,
                                fuel, ride_analysis (report), map_links (Apple/Google links, geo:, lat,lon)
  data/services/                local_store (JSON files), location (geolocator), motion (sensors_plus),
                                routing (Valhalla), place_search (Photon + link loader)
  data/repositories/            Ride, Settings, Garage (ChangeNotifier, saved on change), Place, Route, Sensor
  shared/                       theme.dart, format.dart, app_scope.dart (Repositories), view_model_scope.dart
  shared/widgets/                buttons, grouped, ride_row, line_chart,
                                osm_map (tiles + markers), ride_track_map, bike_picture
  screens/<name>/                each screen and its ChangeNotifier view model live together
```

- Repositories reach widgets through `AppScope` (an InheritedWidget holding `Repositories`, no provider/get_it).
- Persistence: `LocalStore` reads synchronously (one JSON file per key in Application Support). Rides keep
  summaries in the `rides` index and each track under `ride-points-<id>`, read with `RideRepository.points`.
  Tests use `MemoryLocalStore`.
  `AppScope.selectedTab` switches tabs from anywhere.
- Each screen is built with `ViewModelScope<T>(create: (scope) => VM(...), builder: ...)`, which
  creates the view model once and disposes it. Views take `viewModel` as a constructor argument.
- View models take repositories as private named parameters (`required this._rides`, Dart 3.12).
- `RootShell` uses a Material `NavigationBar` with an `IndexedStack` and a nested `Navigator` per tab
  (Home, Navigate, History, Garage, Map). Settings pushes inside the Home tab (navigation bar stays).
  Ride Detail and the Cockpit push on the root navigator (`rootNavigator: true`) so they cover the
  navigation bar.
  The cockpit is a `fullscreenDialog` route.

## Design rules

- Use `MaterialApp`, Material 3 themes, Material widgets and Material icons.
- Maps: `OsmMap` (flutter_map) with the OpenStreetMap Foundation's standard tiles, darkened with
  `darkModeTileBuilder` in dark mode. Not the Humanitarian server (draws Nepali names as boxes) and not
  CARTO (now needs an API key). Respect the OSM tile policy: user agent `com.rupandhungana.raider`.
- Colours: `AppColors` in `shared/theme.dart`, resolved through the active Material color scheme.
  Always use `context.resolve(...)`; never hard-code hex in screens.
- Text: `AppText(text, style: TextStyles.x, color: AppColors.y)` with shared sizes (largeTitle 32,
  title2 22, title3 20, headline 16 semibold, body 16, subheadline 14, footnote 12, caption2 11).
  Numbers that change use `tabular: true`.
- Layout: 16 pt screen margins, inset-grouped cards with 16 pt radius (`InsetCard`, `InsetList`,
  `SectionHeader`, `SectionFooter`, `StatTile`, `StatGrid`), scroll content padded past the tab bar.
- Shared UI uses Material styling. Use `InsetCard` and `CircleIconButton` from `shared/widgets/`,
  and use the Material `NavigationBar` in `RootShell` for tabs.
- Copy and labels: **never use em dashes** (Rupan's rule, everywhere: UI text, comments, docs,
  chat replies). Use a middle dot (·), comma, colon or a new sentence.
- Every control must do something real; don't add switches or buttons that do nothing.

## What's real and what's simulated

Everything from the Expo app is ported except the items listed under "Not ported" below.
- Real: GPS recording (speed, distance, moving time, track) through `RideRecorder` with the Expo app's
  accuracy rules; lean from gravity (accelerometer minus user acceleration) through `LeanFilter`; crash
  detection with a 30 s "Are you OK?" countdown that opens an SMS (and a Call button) to the emergency
  contact; screen kept awake while riding.
- Real: Navigate uses the rider's location, Photon search, pasted Apple/Google Maps links, long-press to drop
  a pin, Valhalla motorcycle routes with alternatives and Fastest/Twisty styles. A ride started from a trip
  gets turn-by-turn guidance on a heading-up map, turn haptics, rerouting and arrival.
- Real: rides, settings and the garage are saved and survive restarts. Free rides are renamed
  "Start to End" from reverse geocoding after saving.
- Real: Garage (odometer, service reminders, fuel log with economy, achievements), Map tab (claimed roads,
  top routes), share cards (5 layouts, 6 backgrounds, 3 shapes, rendered at 1080 wide), ride report with a
  PDF to share.
- Simulated on purpose: Settings > Developer mode adds a Simulate button to the ride screen (45 km/h along
  the trip's route or round a loop), for the Simulator and demos.
- Not ported: the 3D bike (uses PNG renders of the MT-15 and Bullet instead), the iOS share extension
  (paste a maps link into Navigate search instead), TomTom traffic and map styles (need a key), ride
  screen orientation (the app is portrait only), the welcome splash.
- The app starts with no rides. Tests and the screen tour use `test/fakes.dart` (`TestApp`, fake GPS and
  motion, MockClient for Photon/Valhalla, seven sample rides with tracks).

## Testing notes

- Widget tests run at iPhone 14 size: set `tester.view.physicalSize = Size(1170, 2532)` and
  `devicePixelRatio = 3`, and `addTearDown(tester.view.reset)`.
- The cockpit animates forever (timer + speed streaks), so `pumpAndSettle` times out there. Use
  `pump()` then `pump(const Duration(milliseconds: 600))` after opening it.
- Find icon-only buttons with `find.bySemanticsLabel('Back' | 'Settings' | 'Close trip' | ...)`.
- Build widget tests on `TestApp` from `test/fakes.dart`: `RaiderApp(repositories: TestApp().repositories)`.
  Drive GPS with `app.location.send(Fix(...))`. Network map tiles fail quietly in tests.

## Likely next steps

1. Road intelligence in the app itself: chokepoint map and time lost per chowk by hour (logic is in
   `ride_analysis.dart`, shown today only in the report).
2. Background location so recording continues with the screen locked (needs `UIBackgroundModes`).
3. A share extension so Apple/Google Maps can send places straight to Raider.
4. A 3D bike (e.g. flutter_scene or a model viewer) in place of the PNG renders.

Before adding any new package, check for a skill with `npx skills find <topic>` and install it at
project level (`npx skills add <owner/repo@skill> -y`, no `-g`); otherwise read the package's docs or
source first.
