# Raider

A Flutter motorcycle ride, navigation, and safety app built for riders in Kathmandu.

## Features

- **Welcome onboarding:** First-launch welcome splash with bike model selection that persists through app settings.
- **Home & cockpit:** Bike preview, ride totals, 7-day distance chart, recent rides, live speed, moving time, GPS signal status, lean angle tracking via `LeanFilter`, and simulated rides when Developer mode is enabled in Settings.
- **Navigation:** Rider location tracking, Photon place search, pasted Apple/Google Maps links and `geo:` URIs, long-press pin placement, Valhalla motorcycle routing (Fastest and Twisty), turn-by-turn guidance, and rerouting.
- **Safety:** Crash detection (`CrashDetector`) with a countdown alert and quick SMS/call actions for the configured emergency contact.
- **History, reports & sharing:** Weekly and monthly ride grouping, detailed ride tracks, day/night speed and chokepoint analysis, an interactive hour-filtered chokepoint map, A4 PDF ride reports, and shareable ride cards across multiple layouts and backgrounds.
- **Garage:** Odometer offset tracking, service interval reminders, full-tank fuel economy logging with entry deletion, and 11 riding achievements.
- **Map:** Claimed-road coverage (~45 m grid cells) with toggleable cell overlay and top route rankings by distance, speed, or ride frequency on OpenStreetMap tiles.
- **Settings:** Light, dark, and system appearance, metric/imperial units, bike model and custom name, speed effects, crash detection, emergency contact, and developer simulation toggle.

## Architecture

The codebase follows a layered MVVM structure:

- `lib/domain/models/`: Immutable data models (`Ride`, `RoutePoint`, `Place`, `NavRoute`, `Garage`, `AppSettings`) with JSON serialization.
- `lib/domain/logic/`: Pure Dart calculations (`geo`, `ride_recorder`, `lean_filter`, `crash_detector`, `guidance`, `claims`, `achievements`, `fuel`, `ride_analysis`, `map_links`).
- `lib/data/services/` & `lib/data/repositories/`: Local JSON persistence (`LocalStore`), GPS/motion sensors, Photon search, Valhalla routing, and `ChangeNotifier` repositories exposed through `AppScope`.
- `lib/screens/<feature>/`: Screens paired with `ChangeNotifier` view models scoped via `ViewModelScope`.
- `lib/shared/`: Shared theme, formatting helpers, and reusable widgets.

## UI style

Raider uses Material 3 (`AppTheme.light` and `AppTheme.dark` in `lib/shared/theme.dart`) with semantic tokens resolved through `context.resolve(AppColors.x)`.

- **Layout:** 16 pt screen margins (`Spacing.md`), grouped surfaces (`AppColors.groupedBackground`), and 16 pt rounded inset cards (`InsetCard`, `InsetList`, `SectionHeader`, `SectionFooter`).
- **Navigation:** First launch opens `WelcomeScreen` before switching to `RootShell`, which uses a Material `NavigationBar` with five tabs (Home, Navigate, History, Garage, Map) and a nested `Navigator` per tab.
- **Typography:** Shared `AppText` styles (`largeTitle`, `title2`, `title3`, `headline`, `body`, `subheadline`, `footnote`, `caption2`), with tabular figures (`tabular: true`) for live numeric readouts.
- **Controls:** Shared `CircleIconButton` and Material widgets; OpenStreetMap tiles rendered through `OsmMap` (using `darkModeTileBuilder` in dark mode).

## Getting Started

Requires Flutter 3.44+ and Dart 3.12.2+.

```sh
flutter pub get
flutter analyze
flutter test
```

Run the app or the integration screen tour on a connected simulator or device:

```sh
flutter run -d <device-id>
flutter test integration_test/screen_tour_test.dart -d <device-id>
```
