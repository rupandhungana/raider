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

/// Weighted average fuel economy across valid full-tank intervals.
double? averageFuelEconomy(List<FuelEntry> fuel) {
  final byOdometer = [...fuel]..sort((a, b) => a.odometerKm.compareTo(b.odometerKm));
  var distanceKm = 0.0;
  var litres = 0.0;

  for (var i = 1; i < byOdometer.length; i++) {
    final previous = byOdometer[i - 1];
    final current = byOdometer[i];
    final intervalKm = current.odometerKm - previous.odometerKm;
    if (intervalKm <= 0 || current.litres <= 0) continue;
    distanceKm += intervalKm;
    litres += current.litres;
  }

  return litres == 0 ? null : distanceKm / litres;
}

/// Kilometres until [job] is due (negative when overdue), or null if it was never logged.
double? serviceDueInKm(Garage garage, ServiceJob job, double odometerKm) {
  final last = garage.lastServiceKm[job];
  return last == null ? null : last + job.intervalKm - odometerKm;
}
