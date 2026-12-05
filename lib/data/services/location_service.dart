import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/logic/ride_recorder.dart';

enum LocationAccess { granted, denied, deniedForever, off }

/// The phone's GPS, through geolocator.
class LocationService {
  /// [platform] can be set in tests to check the settings each OS needs.
  const LocationService({this.platform});

  final TargetPlatform? platform;

  bool get backgroundAccessRequiresSettings =>
      (platform ?? defaultTargetPlatform) == TargetPlatform.iOS;

  /// Checks the current location permission without showing an OS prompt.
  Future<LocationAccess> checkAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.off;
    return _mapPermission(await Geolocator.checkPermission());
  }

  /// Asks for permission if it hasn't been decided yet.
  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.off;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied)
      permission = await Geolocator.requestPermission();
    return _mapPermission(permission);
  }

  static LocationAccess _mapPermission(LocationPermission permission) =>
      switch (permission) {
        LocationPermission.always ||
        LocationPermission.whileInUse => LocationAccess.granted,
        LocationPermission.deniedForever => LocationAccess.deniedForever,
        _ => LocationAccess.denied,
      };

  /// Checks whether location is allowed while the app is in the background.
  Future<bool> checkBackgroundAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    return await Geolocator.checkPermission() == LocationPermission.always;
  }

  /// Requests background access after explaining why it is needed.
  ///
  /// On iOS the rider must choose Always in Settings. Android can request the
  /// permission explicitly, and fall back to Settings if the request is denied.
  Future<bool> requestBackgroundAccess() async {
    if (!await Geolocator.isLocationServiceEnabled() ||
        backgroundAccessRequiresSettings) {
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied)
      permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.whileInUse)
      permission = await Geolocator.requestPermission();
    return permission == LocationPermission.always;
  }

  /// Settings for continuous recording, about one fix a second.
  ///
  /// iOS needs the Always description and UIBackgroundModes in Info.plist.
  /// Android needs a foreground service so the OS keeps the stream alive when
  /// the screen is off.
  LocationSettings get recordingSettings {
    switch (platform ?? defaultTargetPlatform) {
      case TargetPlatform.iOS:
        return AppleSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          activityType: ActivityType.automotiveNavigation,
          pauseLocationUpdatesAutomatically: false,
          allowBackgroundLocationUpdates: true,
        );
      case TargetPlatform.android:
        return AndroidSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 0,
          intervalDuration: const Duration(seconds: 1),
          foregroundNotificationConfig: const ForegroundNotificationConfig(
            notificationTitle: 'Ride recording',
            notificationText: 'Raider is recording your ride.',
            notificationChannelName: 'Ride recording',
            setOngoing: true,
          ),
        );
      default:
        return const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
        );
    }
  }

  /// About one fix a second at the best accuracy, for recording.
  Stream<Fix> fixes() => Geolocator.getPositionStream(
    locationSettings: recordingSettings,
  ).map(_fix);

  /// The last known position straight away, if there is one.
  Future<Fix?> lastKnown() async {
    final p = await Geolocator.getLastKnownPosition();
    return p == null ? null : _fix(p);
  }

  /// A fresh position, good enough for planning a route.
  Future<Fix> current() async => _fix(
    await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    ),
  );

  Future<void> openSettings({bool locationServices = false}) => locationServices
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();

  static Fix _fix(Position p) => Fix(
    point: LatLng(p.latitude, p.longitude),
    time: p.timestamp,
    accuracyM: p.accuracy,
    speed: p.speed >= 0 && p.speedAccuracy >= 0 ? p.speed : null,
  );
}
