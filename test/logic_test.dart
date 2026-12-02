import 'package:flutter_test/flutter_test.dart';
import 'package:raider/domain/logic/garage_logic.dart';
import 'package:raider/domain/logic/map_logic.dart';
import 'package:raider/domain/models/garage_models.dart';

void main() {
  test('claiming repeat points produces one 45 m cell', () {
    const points = <({double lat, double lon})>[
      (lat: 27.7172, lon: 85.3240),
      (lat: 27.7172, lon: 85.3240),
    ];
    expect(claimUniqueCells(points).length, 1);
  });

  test('neighbouring fuel entries can recompute economy', () {
    final entries = [
      FuelFillUp(id: 'a', at: DateTime(2026), odometerKm: 1000, litres: 10),
      FuelFillUp(id: 'b', at: DateTime(2026, 1, 2), odometerKm: 1200, litres: 10),
      FuelFillUp(id: 'c', at: DateTime(2026, 1, 3), odometerKm: 1400, litres: 10),
    ];
    expect(calculateFuelEconomy(entries), 20);

    entries.removeAt(1);
    expect(calculateFuelEconomy(entries), 40);
  });

  test('achievement unlocks use explicit thresholds', () {
    final achievements = evaluateAchievements(
      rideCount: 5,
      distanceKm: 55,
      highestAverageKmh: 42,
      claimedCellCount: 12,
      fuelFillUpCount: 3,
    );
    expect(achievements.where((a) => a.unlocked).length, 6);
  });

  test('routes rank longest, fastest, and most ridden', () {
    final routes = [
      MapRoute(id: 'a', name: 'A', distanceKm: 10, averageKmh: 20, rideCount: 4, points: const []),
      MapRoute(id: 'b', name: 'B', distanceKm: 20, averageKmh: 15, rideCount: 2, points: const []),
      MapRoute(id: 'c', name: 'C', distanceKm: 8, averageKmh: 40, rideCount: 7, points: const []),
    ];
    expect(rankRoutes(routes, 'longest').first.id, 'b');
    expect(rankRoutes(routes, 'fastest').first.id, 'c');
    expect(rankRoutes(routes, 'ridden').first.id, 'c');
  });
}
