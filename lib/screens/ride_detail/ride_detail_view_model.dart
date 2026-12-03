import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/logic/geo.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';
import '../../shared/format.dart';

class RideDetailViewModel extends ChangeNotifier {
  RideDetailViewModel({required this.rideId, required this._rides, required this._settings}) {
    _rides.addListener(notifyListeners);
    _settings.addListener(notifyListeners);
  }

  final String rideId;
  final RideRepository _rides;
  final SettingsRepository _settings;

  static const _chartSamples = 120;

  /// Null once the ride has been deleted.
  Ride? get ride => _rides.byId(rideId);
  Units get units => _settings.settings.units;

  late final List<RoutePoint> points = _rides.points(rideId);
  late final List<LatLng> track = downsample([for (final p in points) LatLng(p.lat, p.lon)], 600);

  /// Speed in km/h, sampled evenly across the ride.
  late final List<double> speedSamples = downsample([for (final p in points) p.speedKmh], _chartSamples);

  /// Lean in degrees, positive right; empty for rides recorded without the motion sensor.
  late final List<double> leanSamples = downsample([
    for (final p in points)
      if (p.lean != null) p.lean!,
  ], _chartSamples);

  /// A plain-text summary to send with the ride image.
  String get summary {
    final r = ride;
    if (r == null) return '';
    return 'Raider ride: ${r.route}, ${formatRideDate(r.startedAt)}. '
        '${formatDistance(r.distanceKm, units)} ${distanceUnit(units)} in ${formatMinutes(r.moving)}, '
        'average ${formatSpeed(r.averageKmh, units)} ${speedUnit(units)}, top ${formatSpeed(r.topKmh, units)} ${speedUnit(units)}.';
  }

  void delete() => _rides.remove(rideId);

  @override
  void dispose() {
    _rides.removeListener(notifyListeners);
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
