import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/logic/claims.dart';
import '../../domain/logic/geo.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';

/// Every road the rider has recorded, painted on one map, with their best routes.
class RideMapViewModel extends ChangeNotifier {
  RideMapViewModel({required this._rides, required this._settings}) {
    _rides.addListener(_ridesChanged);
    _settings.addListener(notifyListeners);
  }

  final RideRepository _rides;
  final SettingsRepository _settings;

  Units get units => _settings.settings.units;

  List<RideTrack>? _tracks;
  List<RideTrack> get tracks => _tracks ??= [
    for (final ride in _rides.rides)
      if (_rides.points(ride.id).length > 1) RideTrack(ride, _rides.points(ride.id)),
  ];

  /// Each ride's line on the map, thinned for drawing.
  late Map<String, List<LatLng>> lines = _lines();
  Map<String, List<LatLng>> _lines() => {
    for (final t in tracks) t.ride.id: downsample([for (final p in t.points) LatLng(p.lat, p.lon)], 400),
  };

  List<List<LatLng>>? _cellPolygons;

  /// Polygon footprints for each unique 45 m road cell claimed across [tracks].
  List<List<LatLng>> get claimedCellPolygons => _cellPolygons ??= claimedCellPolygonsOf(tracks);

  double get claimedKm => claimedKmOf(tracks);
  int get claimedCellCount => claimedCellCountOf(tracks);
  int get uniqueRouteCount => uniqueRouteCountOf(tracks);

  RouteRanking _ranking = RouteRanking.longest;
  RouteRanking get ranking => _ranking;
  List<TopRoute> get top => topRoutes(tracks, _ranking);

  String? _selected;

  /// The ride highlighted on the map, if any.
  String? get selected => _selected;

  /// Full ride metadata for [selected], when one is highlighted.
  Ride? get selectedRide {
    final id = _selected;
    if (id == null) return null;
    for (final t in tracks) {
      if (t.ride.id == id) return t.ride;
    }
    return null;
  }

  bool _showClaimGrid = false;

  /// Whether the unique 45 m cell grid overlay is shown on the map.
  bool get showClaimGrid => _showClaimGrid;

  /// Points to fit in view: the selected ride, or every ride.
  List<LatLng> get focus => _selected == null ? [for (final l in lines.values) ...l] : lines[_selected] ?? const [];
  int _focusRevision = 0;

  /// Changes whenever the map should refit to [focus].
  int get focusRevision => _focusRevision;

  void setRanking(RouteRanking value) {
    _ranking = value;
    notifyListeners();
  }

  void select(String id) {
    _selected = _selected == id ? null : id;
    _focusRevision++;
    notifyListeners();
  }

  void clearSelection() {
    if (_selected == null) return;
    _selected = null;
    _focusRevision++;
    notifyListeners();
  }

  void toggleClaimGrid() {
    _showClaimGrid = !_showClaimGrid;
    notifyListeners();
  }

  void _ridesChanged() {
    _tracks = null;
    _cellPolygons = null;
    lines = _lines();
    if (_selected != null && !lines.containsKey(_selected)) _selected = null;
    _focusRevision++;
    notifyListeners();
  }

  @override
  void dispose() {
    _rides.removeListener(_ridesChanged);
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
