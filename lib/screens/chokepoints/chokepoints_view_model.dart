import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/place_repository.dart';
import '../../data/repositories/ride_repository.dart';
import '../../domain/logic/ride_analysis.dart';

/// Map state for traffic chokepoints: aggregates stop hotspots from saved rides,
/// resolves place names, and filters lost time by hour or time-of-day window.
class ChokepointsViewModel extends ChangeNotifier {
  ChokepointsViewModel({required this._rides, required this._places}) {
    _rides.addListener(_onRidesChanged);
    unawaited(_analyse());
  }

  final RideRepository _rides;
  final PlaceRepository _places;

  bool _disposed = false;
  int _generation = 0;

  RideAnalysis? _analysis;
  ChokepointTimeFilter _timeFilter = ChokepointTimeFilter.all;
  int? _selectedHour;
  LatLng? _selectedPoint;

  /// Null while rides are first being analysed.
  RideAnalysis? get analysis => _analysis;
  bool get loading => _analysis == null;

  ChokepointTimeFilter get timeFilter => _timeFilter;
  int? get selectedHour => _selectedHour;

  List<Chokepoint> get allChokepoints => _analysis?.allChokepoints ?? const [];

  /// Distinct hours (0-23) where at least one chokepoint stop occurred.
  List<int> get activeHours => chokepointHours(allChokepoints);

  /// Chokepoints matching the active hour or time-of-day filter, ranked by lost time.
  List<Chokepoint> get chokepoints {
    if (_selectedHour != null) {
      return filterChokepoints(
        allChokepoints,
        startHour: _selectedHour,
        endHour: _selectedHour! + 1,
      );
    }
    if (_timeFilter != ChokepointTimeFilter.all) {
      return filterChokepoints(
        allChokepoints,
        startHour: _timeFilter.startHour,
        endHour: _timeFilter.endHour,
      );
    }
    return filterChokepoints(allChokepoints);
  }

  double get totalLostSeconds => chokepoints.fold(0, (sum, spot) => sum + spot.seconds);
  int get totalStops => chokepoints.fold(0, (sum, spot) => sum + spot.count);

  /// The currently selected chokepoint in the active filter, or null if cleared/filtered out.
  Chokepoint? get selected {
    final point = _selectedPoint;
    if (point == null) return null;
    for (final spot in chokepoints) {
      if (spot.point == point) return spot;
    }
    return null;
  }

  void setTimeFilter(ChokepointTimeFilter filter) {
    if (_timeFilter == filter && _selectedHour == null) return;
    _timeFilter = filter;
    _selectedHour = null;
    notifyListeners();
  }

  void setHour(int? hour) {
    if (hour != null && (hour < 0 || hour > 23)) {
      throw RangeError.range(hour, 0, 23, 'hour');
    }
    if (_selectedHour == hour && _timeFilter == ChokepointTimeFilter.all) return;
    _selectedHour = hour;
    _timeFilter = ChokepointTimeFilter.all;
    notifyListeners();
  }

  void clearFilters() {
    if (_timeFilter == ChokepointTimeFilter.all && _selectedHour == null) return;
    _timeFilter = ChokepointTimeFilter.all;
    _selectedHour = null;
    notifyListeners();
  }

  void select(Chokepoint? spot) {
    final next = spot?.point;
    if (_selectedPoint == next) return;
    _selectedPoint = next;
    notifyListeners();
  }

  void _onRidesChanged() {
    unawaited(_analyse());
  }

  Future<void> _analyse() async {
    final run = ++_generation;
    final analysis = analyseRides(_rides.rides, _rides.points);
    if (_disposed || run != _generation) return;
    _analysis = analysis;
    notifyListeners();

    await Future.wait([
      for (final spot in analysis.allChokepoints)
        _places
            .describe(spot.point)
            .timeout(const Duration(seconds: 6), onTimeout: () => null)
            .then((found) {
              if (!_disposed && run == _generation) spot.name = found?.name;
            }),
    ]);
    if (!_disposed && run == _generation) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _rides.removeListener(_onRidesChanged);
    super.dispose();
  }
}
