import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:raider/data/repositories/garage_repository.dart';
import 'package:raider/data/repositories/place_repository.dart';
import 'package:raider/data/repositories/ride_repository.dart';
import 'package:raider/data/repositories/route_repository.dart';
import 'package:raider/data/repositories/sensor_repository.dart';
import 'package:raider/data/repositories/settings_repository.dart';
import 'package:raider/data/services/local_store.dart';
import 'package:raider/data/services/location_service.dart';
import 'package:raider/data/services/motion_service.dart';
import 'package:raider/data/services/place_search_service.dart';
import 'package:raider/data/services/routing_service.dart';
import 'package:raider/domain/logic/ride_recorder.dart';
import 'package:raider/domain/models/ride.dart';
import 'package:raider/shared/app_scope.dart';

/// GPS that the test drives: push fixes with [send].
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.access = LocationAccess.granted,
    this.checkedAccess,
    this.backgroundGranted = true,
    this.here = const LatLng(27.7172, 85.3240),
  });

  LocationAccess access;
  LocationAccess? checkedAccess;
  bool backgroundGranted;
  final LatLng here;
  int checkAccessCalls = 0;
  int ensureAccessCalls = 0;
  int checkBackgroundAccessCalls = 0;
  int requestBackgroundAccessCalls = 0;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;
  bool hasFixListener = false;
  TargetPlatform fakePlatform = TargetPlatform.android;
  late final _fixes = StreamController<Fix>.broadcast(
    onListen: () => hasFixListener = true,
    onCancel: () => hasFixListener = false,
  );

  @override
  TargetPlatform? get platform => fakePlatform;

  @override
  bool get backgroundAccessRequiresSettings => fakePlatform == TargetPlatform.iOS;

  @override
  LocationSettings get recordingSettings => const LocationSettings();

  void send(Fix fix) => _fixes.add(fix);

  @override
  Future<LocationAccess> checkAccess() async {
    checkAccessCalls++;
    return checkedAccess ?? access;
  }

  @override
  Future<LocationAccess> ensureAccess() async {
    ensureAccessCalls++;
    return access;
  }

  @override
  Future<bool> checkBackgroundAccess() async {
    checkBackgroundAccessCalls++;
    return backgroundGranted;
  }

  @override
  Future<bool> requestBackgroundAccess() async {
    requestBackgroundAccessCalls++;
    return backgroundGranted;
  }

  @override
  Stream<Fix> fixes() => _fixes.stream;

  @override
  Future<Fix?> lastKnown() async => null;

  @override
  Future<Fix> current() async =>
      Fix(point: here, time: DateTime.now(), accuracyM: 10);

  @override
  Future<void> openSettings({bool locationServices = false}) async {
    if (locationServices) {
      openLocationSettingsCalls++;
    } else {
      openAppSettingsCalls++;
    }
  }
}

class FakeMotionService implements MotionService {
  bool hasSampleListener = false;
  late final _samples = StreamController<MotionSample>.broadcast(
    onListen: () => hasSampleListener = true,
    onCancel: () => hasSampleListener = false,
  );

  void send(MotionSample sample) => _samples.add(sample);

  @override
  Stream<MotionSample> samples() => _samples.stream;
}

/// Answers Photon and Valhalla requests with canned responses.
http.Client fakeHttp() => MockClient((request) async {
  final host = request.url.host;
  if (host == 'photon.komoot.io' && request.url.path == '/api/') {
    return http.Response(
      jsonEncode({
        'features': [
          {
            'geometry': {
              'coordinates': [85.3253, 27.6727],
            },
            'properties': {
              'osm_type': 'W',
              'osm_id': 1,
              'name': 'Patan Durbar Square',
              'city': 'Lalitpur',
              'country': 'Nepal',
            },
          },
          {
            'geometry': {
              'coordinates': [85.3620, 27.7215],
            },
            'properties': {
              'osm_type': 'W',
              'osm_id': 2,
              'name': 'Boudhanath Stupa',
              'city': 'Kathmandu',
              'country': 'Nepal',
            },
          },
        ],
      }),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
  if (host == 'photon.komoot.io') {
    return http.Response(
      jsonEncode({
        'features': [
          {
            'geometry': {
              'coordinates': [85.32, 27.71],
            },
            'properties': {'name': 'Thamel', 'city': 'Kathmandu'},
          },
        ],
      }),
      200,
    );
  }
  if (host == 'valhalla1.openstreetmap.de') {
    return http.Response(jsonEncode(valhallaTrip()), 200);
  }
  return http.Response('', 404);
});

/// A two-turn route from Kathmandu south to Patan, as Valhalla would return it.
Map<String, Object?> valhallaTrip() => {
  'trip': {
    'summary': {'length': 5.2, 'time': 1260},
    'legs': [
      {
        'shape': encodePolyline6(const [
          LatLng(27.7172, 85.3240),
          LatLng(27.7000, 85.3240),
          LatLng(27.7000, 85.3260),
          LatLng(27.6727, 85.3253),
        ]),
        'maneuvers': [
          {'type': 1, 'instruction': 'Head south.', 'begin_shape_index': 0},
          {
            'type': 15,
            'instruction': 'Turn left onto Ring Road.',
            'street_names': ['Ring Road'],
            'begin_shape_index': 1,
          },
          {'type': 10, 'instruction': 'Turn right.', 'begin_shape_index': 2},
          {
            'type': 4,
            'instruction': 'You have arrived at your destination.',
            'begin_shape_index': 3,
          },
        ],
      },
    ],
  },
};

String encodePolyline6(List<LatLng> points) {
  final out = StringBuffer();
  var lastLat = 0, lastLon = 0;
  void encode(int value) {
    var v = value < 0 ? ~(value << 1) : value << 1;
    while (v >= 0x20) {
      out.writeCharCode((0x20 | (v & 0x1f)) + 63);
      v >>= 5;
    }
    out.writeCharCode(v + 63);
  }

  for (final p in points) {
    final lat = (p.latitude * 1e6).round(), lon = (p.longitude * 1e6).round();
    encode(lat - lastLat);
    encode(lon - lastLon);
    lastLat = lat;
    lastLon = lon;
  }
  return out.toString();
}

/// A ride heading north from Kathmandu at a steady [kmh], one fix a second.
List<RoutePoint> track({
  required DateTime start,
  int seconds = 600,
  double kmh = 30,
  double lat = 27.70,
  double lon = 85.32,
}) {
  final step = kmh / 3.6 / 111320;
  return [
    for (var i = 0; i <= seconds; i++)
      RoutePoint(
        lat: lat + i * step,
        lon: lon,
        time: start.millisecondsSinceEpoch + i * 1000,
        speed: kmh / 3.6,
        lean: 0,
      ),
  ];
}

/// Seven rides over the last two weeks, with tracks.
void addSampleRides(RideRepository rides, {DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime at(int daysAgo, int hour) {
    final d = today.subtract(Duration(days: daysAgo));
    return DateTime(d.year, d.month, d.day, hour, 10);
  }

  final samples = [
    (1, 18, 11.2, 'Thimi to Baneshwar'),
    (3, 8, 18.6, 'Bhaktapur to Patan'),
    (4, 17, 5.8, 'Koteshwor loop'),
    (9, 7, 32.1, 'Ring Road'),
    (10, 19, 8.4, 'Baneshwar to Thamel'),
    (12, 8, 15.9, 'Kalanki to Koteshwor'),
    (13, 16, 24.7, 'Nagarkot climb'),
  ];
  for (final (i, (daysAgo, hour, km, route)) in samples.indexed) {
    final start = at(daysAgo, hour);
    final seconds = (km / 30 * 3600).round();
    rides.add(
      Ride(
        id: 'sample-$i',
        startedAt: start,
        moving: Duration(seconds: seconds),
        distanceKm: km,
        topKmh: 60,
        maxLeanLeft: 20 + i,
        maxLeanRight: 22 + i,
        route: route,
        bikeName: 'MT-15',
      ),
      track(start: start, seconds: seconds, lon: 85.30 + i * 0.01),
    );
  }
}

class TestApp {
  TestApp({LocalStore? store, bool withRides = true, bool? welcomeSeen})
    : store = store ?? MemoryLocalStore(),
      location = FakeLocationService(),
      motion = FakeMotionService() {
    final client = fakeHttp();
    repositories = Repositories(
      rides: RideRepository(this.store),
      settings: SettingsRepository(this.store),
      garage: GarageRepository(this.store),
      places: PlaceRepository(PlaceSearchService(client: client)),
      routes: RouteRepository(RoutingService(client: client)),
      sensors: SensorRepository(location: location, motion: motion),
    );
    settings = repositories.settings;
    if (welcomeSeen ?? (store == null)) {
      settings.update((s) => s.copyWith(welcomeSeen: true));
    }
    if (withRides) addSampleRides(repositories.rides);
  }

  final LocalStore store;
  final FakeLocationService location;
  final FakeMotionService motion;
  late final Repositories repositories;
  late final SettingsRepository settings;
}
