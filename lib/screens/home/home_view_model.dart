import 'package:flutter/foundation.dart';

import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';

class DayDistance {
  const DayDistance(this.day, this.km);

  final DateTime day;
  final double km;
}

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({required this._rides, required this._settings, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _rides.addListener(notifyListeners);
    _settings.addListener(notifyListeners);
  }

  final RideRepository _rides;
  final SettingsRepository _settings;
  final DateTime Function() _clock;

  static const recentCount = 2;

  AppSettings get settings => _settings.settings;
  List<Ride> get recent => _rides.rides.take(recentCount).toList();
  bool get hasMoreRides => _rides.rides.length > recentCount;
  int get rideCount => _rides.rides.length;
  double get totalKm => _rides.rides.fold(0, (sum, r) => sum + r.distanceKm);
  Duration get movingTime => _rides.rides.fold(Duration.zero, (sum, r) => sum + r.moving);

  /// Distance per calendar day for the last seven days, oldest first, ending today.
  List<DayDistance> get lastSevenDays {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      final km = _rides.rides
          .where((r) => r.startedAt.year == day.year && r.startedAt.month == day.month && r.startedAt.day == day.day)
          .fold<double>(0, (sum, r) => sum + r.distanceKm);
      return DayDistance(day, km);
    });
  }

  double get weekKm => lastSevenDays.fold(0, (sum, d) => sum + d.km);

  @override
  void dispose() {
    _rides.removeListener(notifyListeners);
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
