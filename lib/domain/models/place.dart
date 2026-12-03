import 'package:latlong2/latlong.dart';

/// A destination the rider can navigate to: a search result, a dropped pin or a shared link.
class Place {
  const Place({required this.id, required this.name, required this.address, required this.point, this.distanceKm});

  final String id;
  final String name;
  final String address;
  final LatLng point;

  /// Straight-line distance from the rider when the place was found, if known.
  final double? distanceKm;

  Place copyWith({String? name, String? address}) =>
      Place(id: id, name: name ?? this.name, address: address ?? this.address, point: point, distanceKm: distanceKm);
}
