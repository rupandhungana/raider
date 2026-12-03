import 'dart:math' as math;

import '../models/ride.dart';

class Achievement {
  const Achievement(this.id, this.title, this.detail, this.progress);

  final String id;
  final String title;
  final String detail;

  /// 0 to 1 toward unlocking.
  final double progress;

  bool get unlocked => progress >= 1;
}

/// Longest run of consecutive calendar days with at least one ride.
int _longestStreak(List<Ride> rides) {
  final days = {for (final r in rides) DateTime.utc(r.startedAt.year, r.startedAt.month, r.startedAt.day)}.toList()
    ..sort();
  var best = 0, run = 0;
  for (var i = 0; i < days.length; i++) {
    run = i > 0 && days[i].difference(days[i - 1]).inDays == 1 ? run + 1 : 1;
    best = math.max(best, run);
  }
  return best;
}

Achievement _goal(String id, String title, String detail, num value, num target) =>
    Achievement(id, title, detail, math.min(1, value / target).toDouble());

List<Achievement> achievements(List<Ride> rides) {
  final totalKm = rides.fold<double>(0, (sum, r) => sum + r.distanceKm);
  final longestKm = rides.fold<double>(0, (best, r) => math.max(best, r.distanceKm));
  final topKmh = rides.fold<double>(0, (best, r) => math.max(best, r.topKmh));
  final maxLean = rides.fold<int>(0, (best, r) => math.max(best, math.max(r.maxLeanLeft, r.maxLeanRight)));
  final night = rides.any((r) => r.startedAt.hour >= 20 || r.startedAt.hour < 5);
  final early = rides.any((r) => r.startedAt.hour >= 5 && r.startedAt.hour < 7);

  return [
    _goal('first-ride', 'First ride', 'Record your first ride', rides.length, 1),
    _goal('ten-rides', 'Regular', 'Record 10 rides', rides.length, 10),
    _goal('km-100', '100 km', 'Ride 100 km in total', totalKm, 100),
    _goal('km-500', '500 km', 'Ride 500 km in total', totalKm, 500),
    _goal('km-1000', '1,000 km', 'Ride 1,000 km in total', totalKm, 1000),
    _goal('long-ride', 'Long haul', 'Ride 50 km in one go', longestKm, 50),
    _goal('ton-up', 'Ton up', 'Reach 100 km/h', topKmh, 100),
    _goal('knee-down', 'Leaning in', 'Lean 30° in a corner', maxLean, 30),
    _goal('streak', 'Three in a row', 'Ride on 3 days in a row', _longestStreak(rides), 3),
    _goal('night', 'Night rider', 'Start a ride after 8 PM', night ? 1 : 0, 1),
    _goal('early', 'Early bird', 'Start a ride before 7 AM', early ? 1 : 0, 1),
  ];
}
