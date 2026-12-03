import 'package:latlong2/latlong.dart';

import '../logic/geo.dart';

/// Fastest takes main roads; twisty keeps to the smaller ones.
enum RouteStyle {
  fastest('Fastest'),
  twisty('Twisty roads');

  const RouteStyle(this.label);

  final String label;
}

/// One turn-by-turn step.
class Instruction {
  const Instruction({
    required this.offsetM,
    required this.maneuver,
    required this.message,
    required this.point,
    this.street,
  });

  /// Distance from the start of the route, in metres.
  final double offsetM;
  final Maneuver maneuver;

  /// Spoken-style text, such as "Turn right onto Ring Road".
  final String message;
  final LatLng point;
  final String? street;
}

/// A route from the routing service, with the running distance to each point
/// for snapping the rider's position onto it.
class NavRoute {
  NavRoute({required this.points, required this.durationS, required this.instructions})
    : cumulative = cumulativeDistances(points);

  final List<LatLng> points;
  final List<double> cumulative;
  final double durationS;
  final List<Instruction> instructions;

  double get lengthM => cumulative.isEmpty ? 0 : cumulative.last;
}

/// What the rider does next, from the routing service's maneuver types.
enum Maneuver {
  depart,
  straight,
  slightLeft,
  slightRight,
  left,
  right,
  sharpLeft,
  sharpRight,
  uTurn,
  roundabout,
  merge,
  exitLeft,
  exitRight,
  ferry,
  arrive,
}

/// The trip planned on the Navigate tab, handed to the ride screen.
class Trip {
  const Trip({required this.destinationName, required this.destination, required this.route, required this.style});

  final String destinationName;
  final LatLng destination;
  final NavRoute route;
  final RouteStyle style;
}
