/// One accepted GPS fix on a ride.
class RoutePoint {
  const RoutePoint({required this.lat, required this.lon, required this.time, required this.speed, this.lean});

  final double lat;
  final double lon;

  /// Milliseconds since the epoch.
  final int time;

  /// Ground speed in m/s.
  final double speed;

  /// Degrees from upright, positive to the right. Null when the motion sensor had no reading.
  final double? lean;

  double get speedKmh => speed * 3.6;

  Map<String, Object?> toJson() => {'lat': lat, 'lon': lon, 't': time, 'v': speed, 'lean': ?lean};

  factory RoutePoint.fromJson(Map<String, Object?> json) => RoutePoint(
    lat: (json['lat'] as num).toDouble(),
    lon: (json['lon'] as num).toDouble(),
    time: (json['t'] as num).toInt(),
    speed: (json['v'] as num).toDouble(),
    lean: (json['lean'] as num?)?.toDouble(),
  );
}

/// One recorded ride. Its GPS track is stored separately and read with
/// `RideRepository.points`, so lists of rides never load every track.
class Ride {
  const Ride({
    required this.id,
    required this.startedAt,
    required this.moving,
    required this.distanceKm,
    required this.topKmh,
    required this.maxLeanLeft,
    required this.maxLeanRight,
    required this.route,
    this.bikeName = '',
  });

  final String id;
  final DateTime startedAt;

  /// Time spent moving; stops at lights and in jams are left out.
  final Duration moving;
  final double distanceKm;
  final double topKmh;
  final int maxLeanLeft;
  final int maxLeanRight;

  /// A short description of where the ride went, e.g. "Thimi to Baneshwar".
  final String route;

  /// The bike's name when the ride was recorded.
  final String bikeName;

  double get averageKmh => moving.inMilliseconds == 0 ? 0 : distanceKm / (moving.inMilliseconds / 3600000);

  Ride copyWith({String? route}) => Ride(
    id: id,
    startedAt: startedAt,
    moving: moving,
    distanceKm: distanceKm,
    topKmh: topKmh,
    maxLeanLeft: maxLeanLeft,
    maxLeanRight: maxLeanRight,
    route: route ?? this.route,
    bikeName: bikeName,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'startedAt': startedAt.millisecondsSinceEpoch,
    'movingMs': moving.inMilliseconds,
    'distanceKm': distanceKm,
    'topKmh': topKmh,
    'maxLeanLeft': maxLeanLeft,
    'maxLeanRight': maxLeanRight,
    'route': route,
    'bikeName': bikeName,
  };

  factory Ride.fromJson(Map<String, Object?> json) => Ride(
    id: json['id'] as String,
    startedAt: DateTime.fromMillisecondsSinceEpoch((json['startedAt'] as num).toInt()),
    moving: Duration(milliseconds: (json['movingMs'] as num).toInt()),
    distanceKm: (json['distanceKm'] as num).toDouble(),
    topKmh: (json['topKmh'] as num).toDouble(),
    maxLeanLeft: (json['maxLeanLeft'] as num?)?.toInt() ?? 0,
    maxLeanRight: (json['maxLeanRight'] as num?)?.toInt() ?? 0,
    route: json['route'] as String? ?? 'Ride',
    bikeName: json['bikeName'] as String? ?? '',
  );
}
