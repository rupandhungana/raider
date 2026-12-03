import 'package:latlong2/latlong.dart';

import '../../domain/models/nav_route.dart';
import '../services/routing_service.dart';

/// Motorcycle routes between two points.
class RouteRepository {
  RouteRepository(this._service);

  final RoutingService _service;

  /// The best route first, then any alternatives.
  Future<List<NavRoute>> routes(LatLng from, LatLng to, RouteStyle style) => _service.routes(from, to, style);

  /// One route from where the bike is now, heading the way it's going, for rerouting.
  Future<NavRoute> reroute(LatLng from, LatLng to, RouteStyle style, {double? headingDeg}) async =>
      (await _service.routes(from, to, style, headingDeg: headingDeg)).first;
}
