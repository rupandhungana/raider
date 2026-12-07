import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/repositories/garage_repository.dart';
import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/logic/achievements.dart' as goals;
import '../../domain/logic/fuel.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/garage.dart';
import '../../shared/format.dart';

class ServiceStatus {
  const ServiceStatus(this.job, this.dueInKm);

  final ServiceJob job;

  /// Negative when overdue; null until it's been logged once.
  final double? dueInKm;

  bool get overdue => dueInKm != null && dueInKm! < 0;
}

/// The bike: its odometer, service reminders, fuel log and the rider's achievements.
class GarageViewModel extends ChangeNotifier {
  GarageViewModel({required this._garage, required this._rides, required this._settings}) {
    _garage.addListener(notifyListeners);
    _rides.addListener(notifyListeners);
    _settings.addListener(notifyListeners);
  }

  final GarageRepository _garage;
  final RideRepository _rides;
  final SettingsRepository _settings;

  AppSettings get settings => _settings.settings;
  Units get units => settings.units;

  /// Distance recorded in Raider.
  double get recordedKm => _rides.rides.fold(0, (sum, r) => sum + r.distanceKm);

  /// The bike's real odometer: what the rider set it to, plus everything recorded since.
  double get odometerKm => math.max(0, _garage.garage.odometerOffsetKm + recordedKm);

  List<ServiceStatus> get services => [
    for (final job in ServiceJob.values) ServiceStatus(job, serviceDueInKm(_garage.garage, job, odometerKm)),
  ];

  List<FuelEntry> get fuel => _garage.garage.fuel;
  Map<String, double> get economy => fuelEconomy(fuel);
  double? get averageEconomy => averageFuelEconomy(fuel);

  List<goals.Achievement> get achievements => goals.achievements(_rides.rides);
  int get unlockedCount => achievements.where((a) => a.unlocked).length;

  /// [reading] is in the rider's units. Returns false if it isn't a number.
  bool setOdometer(String reading) {
    final value = double.tryParse(reading.replaceAll(',', '').trim());
    if (value == null || value < 0) return false;
    _garage.setOdometer(kmFrom(value, units), recordedKm: recordedKm);
    return true;
  }

  /// [amount] is in litres or gallons, as the rider's units; [cost] is optional.
  bool addFuel(String amount, String cost) {
    final volume = double.tryParse(amount.replaceAll(',', '.').trim());
    if (volume == null || volume <= 0) return false;
    final price = double.tryParse(cost.replaceAll(',', '').trim());
    _garage.addFuel(
      litres: litresFrom(volume, units),
      cost: price != null && price > 0 ? price : null,
      odometerKm: odometerKm,
    );
    return true;
  }

  void deleteFuel(String id) => _garage.deleteFuel(id);

  void markServiced(ServiceJob job) => _garage.markServiced(job, odometerKm);

  @override
  void dispose() {
    _garage.removeListener(notifyListeners);
    _rides.removeListener(notifyListeners);
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
