import '../models/garage.dart';

/// km per litre for each fill-up, by the full-tank method: the distance since
/// the previous fill divided by the litres needed to refill. The oldest entry
/// has no previous fill, so it has no figure.
Map<String, double> fuelEconomy(List<FuelEntry> fuel) {
  final byOdometer = [...fuel]..sort((a, b) => a.odometerKm.compareTo(b.odometerKm));
  return {
    for (var i = 1; i < byOdometer.length; i++)
      if (byOdometer[i].odometerKm > byOdometer[i - 1].odometerKm && byOdometer[i].litres > 0)
        byOdometer[i].id: (byOdometer[i].odometerKm - byOdometer[i - 1].odometerKm) / byOdometer[i].litres,
  };
}

/// Kilometres until [job] is due (negative when overdue), or null if it was never logged.
double? serviceDueInKm(Garage garage, ServiceJob job, double odometerKm) {
  final last = garage.lastServiceKm[job];
  return last == null ? null : last + job.intervalKm - odometerKm;
}
