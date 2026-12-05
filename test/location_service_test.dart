import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:raider/data/services/location_service.dart';

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  bool serviceEnabled = true;
  LocationPermission checkResult = LocationPermission.whileInUse;
  final List<LocationPermission> requestResults = [];
  int checkCalls = 0;
  int requestCalls = 0;
  int openAppSettingsCalls = 0;
  int openLocationSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async {
    checkCalls++;
    return checkResult;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestCalls++;
    if (requestResults.isEmpty) return checkResult;
    return requestResults.removeAt(0);
  }

  @override
  Future<bool> openAppSettings() async {
    openAppSettingsCalls++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    openLocationSettingsCalls++;
    return true;
  }
}

void main() {
  late GeolocatorPlatform originalPlatform;
  late _FakeGeolocatorPlatform fakePlatform;

  setUp(() {
    originalPlatform = GeolocatorPlatform.instance;
    fakePlatform = _FakeGeolocatorPlatform();
    GeolocatorPlatform.instance = fakePlatform;
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalPlatform;
  });

  group('recordingSettings', () {
    test('recording on iOS keeps background updates enabled', () {
      final settings = const LocationService(platform: TargetPlatform.iOS).recordingSettings;
      expect(settings, isA<AppleSettings>());
      expect((settings as AppleSettings).allowBackgroundLocationUpdates, isTrue);
      expect(settings.pauseLocationUpdatesAutomatically, isFalse);
    });

    test('recording on Android uses a foreground service', () {
      final settings = const LocationService(platform: TargetPlatform.android).recordingSettings;
      expect(settings, isA<AndroidSettings>());
      final notifications = (settings as AndroidSettings).foregroundNotificationConfig;
      expect(notifications, isNotNull);
      expect(notifications!.notificationTitle, 'Ride recording');
      expect(notifications.setOngoing, isTrue);
    });

    test('other platforms fall back to plain location settings', () {
      final settings = const LocationService(platform: TargetPlatform.linux).recordingSettings;
      expect(settings.runtimeType, LocationSettings);
    });
  });

  group('permissions', () {
    const service = LocationService();

    test('returns off when location services are disabled without requesting permission', () async {
      fakePlatform.serviceEnabled = false;
      expect(await service.checkAccess(), LocationAccess.off);
      expect(await service.ensureAccess(), LocationAccess.off);
      expect(await service.checkBackgroundAccess(), isFalse);
      expect(await service.requestBackgroundAccess(), isFalse);
      expect(fakePlatform.checkCalls, 0);
      expect(fakePlatform.requestCalls, 0);
    });

    test('returns granted when permission is already whileInUse or always', () async {
      fakePlatform.checkResult = LocationPermission.whileInUse;
      expect(await service.checkAccess(), LocationAccess.granted);
      expect(await service.ensureAccess(), LocationAccess.granted);

      fakePlatform.checkResult = LocationPermission.always;
      expect(await service.checkAccess(), LocationAccess.granted);
      expect(await service.ensureAccess(), LocationAccess.granted);
      expect(fakePlatform.requestCalls, 0);
    });

    test('requests permission when denied and maps granted, denied, and permanently denied', () async {
      fakePlatform.checkResult = LocationPermission.denied;
      expect(await service.checkAccess(), LocationAccess.denied);
      expect(fakePlatform.requestCalls, 0);

      fakePlatform.requestResults.add(LocationPermission.whileInUse);
      expect(await service.ensureAccess(), LocationAccess.granted);

      fakePlatform.requestResults.add(LocationPermission.denied);
      expect(await service.ensureAccess(), LocationAccess.denied);

      fakePlatform.requestResults.add(LocationPermission.deniedForever);
      expect(await service.ensureAccess(), LocationAccess.deniedForever);
      expect(fakePlatform.requestCalls, 3);
    });

    test('returns deniedForever without re-prompting when permanently denied', () async {
      fakePlatform.checkResult = LocationPermission.deniedForever;
      expect(await service.checkAccess(), LocationAccess.deniedForever);
      expect(await service.ensureAccess(), LocationAccess.deniedForever);
      expect(fakePlatform.requestCalls, 0);
    });

    test('background access checks do not prompt, and Android requests can upgrade it', () async {
      const android = LocationService(platform: TargetPlatform.android);
      fakePlatform.checkResult = LocationPermission.always;
      expect(await android.checkBackgroundAccess(), isTrue);
      expect(fakePlatform.requestCalls, 0);

      fakePlatform.checkResult = LocationPermission.whileInUse;
      expect(await android.checkBackgroundAccess(), isFalse);
      expect(fakePlatform.requestCalls, 0);
      fakePlatform.requestResults.add(LocationPermission.always);
      expect(await android.requestBackgroundAccess(), isTrue);

      fakePlatform.requestResults.add(LocationPermission.whileInUse);
      expect(await android.requestBackgroundAccess(), isFalse);

      fakePlatform.checkResult = LocationPermission.denied;
      fakePlatform.requestResults.addAll([LocationPermission.whileInUse, LocationPermission.always]);
      expect(await android.requestBackgroundAccess(), isTrue);

      final callsBefore = fakePlatform.requestCalls;
      fakePlatform.checkResult = LocationPermission.deniedForever;
      expect(await android.requestBackgroundAccess(), isFalse);
      expect(fakePlatform.requestCalls, callsBefore);
    });

    test('iOS sends the rider to Settings instead of requesting Always again', () async {
      const ios = LocationService(platform: TargetPlatform.iOS);
      fakePlatform.checkResult = LocationPermission.whileInUse;

      expect(ios.backgroundAccessRequiresSettings, isTrue);
      expect(await ios.checkBackgroundAccess(), isFalse);
      expect(await ios.requestBackgroundAccess(), isFalse);
      expect(fakePlatform.requestCalls, 0);
    });

    test('openSettings routes to app settings or location services settings', () async {
      await service.openSettings();
      await service.openSettings(locationServices: true);
      expect(fakePlatform.openAppSettingsCalls, 1);
      expect(fakePlatform.openLocationSettingsCalls, 1);
    });
  });
}
