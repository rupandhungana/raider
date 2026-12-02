import '../models/garage_models.dart';

/// Fuel economy is based on consecutive full or qualifying fill-ups.
/// Deleting a fill-up naturally joins the neighbouring odometer readings.
double calculateFuelEconomy(List<FuelFillUp> entries) {
  if (entries.length < 2) return 0;
  final ordered = [...entries]..sort((a, b) => a.odometerKm.compareTo(b.odometerKm));
  double totalDistance = 0;
  double totalLitres = 0;
  for (var i = 1; i < ordered.length; i++) {
    final previous = ordered[i - 1];
    final current = ordered[i];
    final distance = current.odometerKm - previous.odometerKm;
    if (distance <= 0) continue;

    // Partial fills contribute their litres to the distance to the next reading.
    totalLitres += previous.litres;
    totalDistance += distance;
  }
  return totalLitres <= 0 ? 0 : totalDistance / totalLitres;
}

List<Achievement> evaluateAchievements({required int rideCount, required double distanceKm, required double highestAverageKmh, required int claimedCellCount, required int fuelFillUpCount}) {
  const criteria = <({String id, String title, String description, bool Function() unlock})>[];
  // Static criteria are evaluated against the supplied rider statistics.
  final values = <Achievement>[];
  void add(String id, String title, String description, bool unlocked) =>
      values.add(Achievement(id: id, title: title, description: description, unlocked: unlocked));
  add('first_ride', 'First Spin', 'Complete your first ride', rideCount >= 1);
  add('five_rides', 'Frequent Rider', 'Complete 5 rides', rideCount >= 5);
  add('twenty_rides', 'Road Regular', 'Complete 20 rides', rideCount >= 20);
  add('50_km', 'Half Century', 'Ride 50 km in total', distanceKm >= 50);
  add('500_km', 'Distance Devotee', 'Ride 500 km in total', distanceKm >= 500);
  add('1000_km', 'Road Legend', 'Ride 1,000 km in total', distanceKm >= 1000);
  add('fast_40', 'Quick Off', 'Average above 40 km/h on a ride', highestAverageKmh >= 40);
  add('fast_60', 'Speed Seeker', 'Average above 60 km/h on a ride', highestAverageKmh >= 60);
  add('mapper_10', 'Map Marker', 'Claim 10 unique 45 m cells', claimedCellCount >= 10);
  add('mapper_100', 'Street Atlas', 'Claim 100 unique 45 m cells', claimedCellCount >= 100);
  add('fuel_log', 'Fuel Keeper', 'Log 3 fuel fill-ups', fuelFillUpCount >= 3);
  return values;
}
