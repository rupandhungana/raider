import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/place_repository.dart';
import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/logic/ride_analysis.dart';
import '../../domain/models/app_settings.dart';
import './report_pdf.dart';

/// Traffic and riding patterns from every saved track: day against night,
/// time of day, chokepoints and speeds, with a PDF to share.
class ReportViewModel extends ChangeNotifier {
  ReportViewModel({required this._rides, required this._settings, required this._places}) {
    unawaited(_analyse());
  }

  final RideRepository _rides;
  final SettingsRepository _settings;
  final PlaceRepository _places;
  bool _disposed = false;

  Units get units => _settings.settings.units;

  RideAnalysis? _analysis;

  /// Null while the rides are being worked through.
  RideAnalysis? get analysis => _analysis;

  Future<void> _analyse() async {
    final analysis = analyseRides(_rides.rides, _rides.points);
    _analysis = analysis;
    notifyListeners();
    // Name the chokepoints; coordinates stand in for any lookup that fails or is slow.
    await Future.wait([
      for (final spot in analysis.chokepoints)
        _places
            .describe(spot.point)
            .timeout(const Duration(seconds: 6), onTimeout: () => null)
            .then((found) => spot.name = found?.name),
    ]);
    if (!_disposed) notifyListeners();
  }

  Future<Uint8List> pdf() =>
      buildRideReport(_analysis!, units: units, bike: _settings.settings.bikeName);

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
