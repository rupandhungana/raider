import 'package:flutter/foundation.dart';

import '../../domain/models/garage.dart';
import '../services/local_store.dart';

/// The bike's odometer, fuel log and service history, saved as they change.
class GarageRepository extends ChangeNotifier {
  GarageRepository(this._store) : _garage = _load(_store);

  final LocalStore _store;
  Garage _garage;

  static const _key = 'garage';

  static Garage _load(LocalStore store) => switch (store.read(_key)) {
    final Map<Object?, Object?> json => Garage.fromJson(
      json.cast<String, Object?>(),
    ),
    _ => const Garage(),
  };

  Garage get garage => _garage;

  /// Sets the odometer to the bike's real reading, given the distance already recorded in rides.
  void setOdometer(double readingKm, {required double recordedKm}) =>
      _commit(_garage.copyWith(odometerOffsetKm: readingKm - recordedKm));

  void addFuel({
    required double litres,
    double? cost,
    required double odometerKm,
    DateTime? date,
  }) {
    final when = date ?? DateTime.now();
    final entry = FuelEntry(
      id: '${when.microsecondsSinceEpoch}',
      date: when,
      litres: litres,
      cost: cost,
      odometerKm: odometerKm,
    );
    _commit(_garage.copyWith(fuel: [entry, ..._garage.fuel]));
  }

  void deleteFuel(String id) => _commit(
    _garage.copyWith(fuel: _garage.fuel.where((f) => f.id != id).toList()),
  );

  void markServiced(ServiceJob job, double odometerKm) => _commit(
    _garage.copyWith(
      lastServiceKm: {..._garage.lastServiceKm, job: odometerKm},
    ),
  );

  void _commit(Garage next) {
    _garage = next;
    _store.write(_key, _garage.toJson());
    notifyListeners();
  }
}
