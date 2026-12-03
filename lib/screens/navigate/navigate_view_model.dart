import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../data/repositories/place_repository.dart';
import '../../data/repositories/route_repository.dart';
import '../../data/repositories/sensor_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/services/location_service.dart';
import '../../data/services/place_search_service.dart';
import '../../data/services/routing_service.dart';
import '../../domain/logic/map_links.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/nav_route.dart';
import '../../domain/models/place.dart';

enum LocationState { pending, ready, denied, off }

/// Something the map should do once: centre on a point, or fit some points in view.
class CameraRequest {
  CameraRequest.center(LatLng this.center, {this.zoom = 14}) : fit = null;
  CameraRequest.fit(List<LatLng> this.fit) : center = null, zoom = null;

  final LatLng? center;
  final double? zoom;
  final List<LatLng>? fit;
}

/// Choose where to ride: search, paste a maps link or drop a pin, pick a route
/// style and one of the routes, then start a guided ride.
class NavigateViewModel extends ChangeNotifier {
  NavigateViewModel({
    required this._places,
    required this._routes,
    required this._sensors,
    required this._settings,
  }) {
    _settings.addListener(notifyListeners);
    unawaited(_locate());
  }

  final PlaceRepository _places;
  final RouteRepository _routes;
  final SensorRepository _sensors;
  final SettingsRepository _settings;
  bool _disposed = false;

  Units get units => _settings.settings.units;

  // Where the rider is

  LatLng? _here;
  LatLng? get here => _here;
  LocationState _locationState = LocationState.pending;
  LocationState get locationState => _locationState;
  bool _needsLocationRationale = false;
  bool get needsLocationRationale => _needsLocationRationale;
  bool _permanentlyDenied = false;
  bool get permanentlyDenied => _permanentlyDenied;

  CameraRequest? _camera;

  /// The latest camera move for the map to make; the map remembers which it has made.
  CameraRequest? get camera => _camera;

  Future<void> _locate() async {
    final access = await _sensors.checkAccess();
    if (_disposed) return;
    _applyAccess(access);
    if (access != LocationAccess.granted) {
      notifyListeners();
      return;
    }
    await _startLocating();
  }

  void _applyAccess(LocationAccess access, {bool afterPrompt = false}) {
    switch (access) {
      case LocationAccess.granted:
        _locationState = LocationState.ready;
        _needsLocationRationale = false;
        _permanentlyDenied = false;
      case LocationAccess.off:
        _locationState = LocationState.off;
        _needsLocationRationale = false;
        _permanentlyDenied = false;
      case LocationAccess.deniedForever:
        _locationState = LocationState.denied;
        _needsLocationRationale = false;
        _permanentlyDenied = true;
      case LocationAccess.denied:
        _locationState = LocationState.denied;
        _needsLocationRationale = !afterPrompt;
        _permanentlyDenied = false;
    }
  }

  Future<void> _startLocating() async {
    try {
      await for (final fix in _sensors.locate()) {
        if (_disposed) return;
        final first = _here == null;
        _here = fix.point;
        _locationState = LocationState.ready;
        if (first) _camera = CameraRequest.center(fix.point);
        notifyListeners();
        if (first && _destination != null) unawaited(_fetchRoutes());
      }
    } on Exception {
      if (_disposed || _here != null) return;
      _locationState = LocationState.off;
      notifyListeners();
    }
  }

  /// Requests OS location permission after the rider has seen why it is needed.
  Future<void> requestLocationAccess() async {
    if (_disposed) return;
    final access = await _sensors.ensureAccess();
    if (_disposed) return;
    _applyAccess(access, afterPrompt: true);
    if (access != LocationAccess.granted) {
      notifyListeners();
      return;
    }
    _locationState = LocationState.pending;
    notifyListeners();
    await _startLocating();
  }

  void recenter() {
    final here = _here;
    if (here == null) return;
    _camera = CameraRequest.center(here, zoom: 15);
    notifyListeners();
  }

  Future<void> openLocationSettings() => _sensors.openSettings(
    locationServices: _locationState == LocationState.off,
  );

  // Search

  bool _searchOpen = false;
  bool get searchOpen => _searchOpen;
  String _query = '';
  String get query => _query;
  List<Place> _results = const [];
  List<Place> get results => _results;
  bool _searching = false;
  bool get searching => _searching;
  String? _searchError;
  String? get searchError => _searchError;
  Timer? _debounce;
  int _searchId = 0;

  void beginSearch() {
    _searchOpen = true;
    notifyListeners();
  }

  void endSearch() {
    _searchOpen = false;
    _debounce?.cancel();
    notifyListeners();
  }

  /// Searches as the rider types, after a short pause. A pasted maps link or "lat, lon" goes straight there.
  void updateQuery(String value) {
    _query = value;
    _debounce?.cancel();
    final text = value.trim();
    if (looksLikeSharedPlace(text)) {
      unawaited(openShared(text));
      return;
    }
    if (text.length < 2) {
      _searchId++;
      _results = const [];
      _searching = false;
      _searchError = null;
      notifyListeners();
      return;
    }
    _searching = true;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 300), () => _search(text));
  }

  Future<void> _search(String text) async {
    final id = ++_searchId;
    try {
      final found = await _places.search(text, near: _here);
      if (_disposed || id != _searchId) return;
      _results = found;
      _searchError = null;
    } on PlaceSearchException catch (e) {
      if (_disposed || id != _searchId) return;
      _searchError = e.message;
    }
    _searching = false;
    notifyListeners();
  }

  /// Sets the destination from a pasted maps link, "lat, lon", or a place name.
  Future<void> openShared(String text) async {
    _searchOpen = false;
    _searching = true;
    notifyListeners();
    final id = ++_searchId;
    Place? place;
    try {
      place = await _places.fromShared(text, near: _here);
    } on PlaceSearchException catch (e) {
      _searchError = e.message;
    }
    if (_disposed || id != _searchId) return;
    _searching = false;
    if (place == null) {
      _searchOpen = true;
      _searchError ??= 'Couldn’t find a place in that link.';
      notifyListeners();
      return;
    }
    choose(place);
  }

  // Destination and routes

  Place? _destination;
  Place? get destination => _destination;
  RouteStyle _style = RouteStyle.fastest;
  RouteStyle get style => _style;
  List<NavRoute> _routeOptions = const [];
  List<NavRoute> get routes => _routeOptions;
  int _selected = 0;
  int get selectedRoute => _selected;
  NavRoute? get route =>
      _selected < _routeOptions.length ? _routeOptions[_selected] : null;
  bool _routing = false;
  bool get routing => _routing;
  String? _routeError;
  String? get routeError => _routeError;
  int _routeId = 0;

  void choose(Place place) {
    _destination = place;
    _searchOpen = false;
    _query = place.name;
    _results = const [];
    _searchError = null;
    _camera = CameraRequest.center(place.point, zoom: 15);
    notifyListeners();
    unawaited(_fetchRoutes());
  }

  /// Long-press on the map: ride to that spot, named once the lookup comes back.
  Future<void> dropPin(LatLng point) async {
    final place = Place(
      id: 'pin:${point.latitude},${point.longitude}',
      name: 'Dropped Pin',
      address:
          '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
      point: point,
    );
    _destination = place;
    _searchOpen = false;
    _query = '';
    notifyListeners();
    unawaited(_fetchRoutes());
    final described = await _places.describe(point);
    if (_disposed || described == null || _destination?.id != place.id) return;
    _destination = place.copyWith(
      name: described.name,
      address: described.address,
    );
    notifyListeners();
  }

  /// Closes the trip card and clears the route.
  void clearDestination() {
    _routeId++;
    _destination = null;
    _routeOptions = const [];
    _routing = false;
    _routeError = null;
    _query = '';
    notifyListeners();
  }

  void setStyle(RouteStyle style) {
    if (style == _style) return;
    _style = style;
    notifyListeners();
    unawaited(_fetchRoutes());
  }

  void selectRoute(int index) {
    if (index == _selected || index >= _routeOptions.length) return;
    _selected = index;
    notifyListeners();
  }

  void retry() => unawaited(_fetchRoutes());

  Future<void> _fetchRoutes() async {
    final to = _destination?.point;
    final from = _here;
    final id = ++_routeId;
    _routeOptions = const [];
    _selected = 0;
    _routeError = null;
    _routing = to != null && from != null;
    notifyListeners();
    if (to == null || from == null) return;
    try {
      final found = await _routes.routes(from, to, _style);
      if (_disposed || id != _routeId) return;
      _routeOptions = found;
      _camera = CameraRequest.fit([for (final r in found) ...r.points]);
    } on RoutingException catch (e) {
      if (_disposed || id != _routeId) return;
      _routeError = e.message;
    }
    _routing = false;
    notifyListeners();
  }

  /// The planned trip, once there's a route to ride.
  Trip? get trip {
    final place = _destination, r = route;
    if (place == null || r == null) return null;
    return Trip(
      destinationName: place.name,
      destination: place.point,
      route: r,
      style: _style,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
