import 'package:flutter/widgets.dart';

import '../data/repositories/garage_repository.dart';
import '../data/repositories/place_repository.dart';
import '../data/repositories/ride_repository.dart';
import '../data/repositories/route_repository.dart';
import '../data/repositories/sensor_repository.dart';
import '../data/repositories/settings_repository.dart';

/// Every repository the app uses, created once at launch.
class Repositories {
  const Repositories({
    required this.rides,
    required this.settings,
    required this.garage,
    required this.places,
    required this.routes,
    required this.sensors,
  });

  final RideRepository rides;
  final SettingsRepository settings;
  final GarageRepository garage;
  final PlaceRepository places;
  final RouteRepository routes;
  final SensorRepository sensors;
}

/// Hands the repositories to the widget tree, so view models can be built
/// wherever a screen needs one.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.repositories, required this.selectedTab, required super.child});

  final Repositories repositories;
  final ValueNotifier<int> selectedTab;

  RideRepository get rides => repositories.rides;
  SettingsRepository get settings => repositories.settings;
  GarageRepository get garage => repositories.garage;
  PlaceRepository get places => repositories.places;
  RouteRepository get routes => repositories.routes;
  SensorRepository get sensors => repositories.sensors;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => repositories != oldWidget.repositories;
}
