import 'package:flutter/foundation.dart';

import '../../data/repositories/ride_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';
import './share_card.dart';

/// Builds a ride image: shape, layout and background, for the share sheet.
class ShareRideViewModel extends ChangeNotifier {
  ShareRideViewModel({required this.rideId, required this.summary, required this._rides, required this._settings});

  final String rideId;

  /// Text sent along with the image.
  final String summary;
  final RideRepository _rides;
  final SettingsRepository _settings;

  Ride? get ride => _rides.byId(rideId);
  late final List<RoutePoint> points = _rides.points(rideId);
  Units get units => _settings.settings.units;
  BikeModel get bikeModel => _settings.settings.bikeModel;

  ShareFormat _format = ShareFormat.story;
  ShareFormat get format => _format;
  ShareTemplate _template = ShareTemplate.route;
  ShareTemplate get template => _template;
  ShareBackground _background = ShareBackground.dark;
  ShareBackground get background => _background;
  String? _photoPath;
  String? get photoPath => _photoPath;
  bool _busy = false;
  bool get busy => _busy;

  void setFormat(ShareFormat value) {
    _format = value;
    notifyListeners();
  }

  void setTemplate(ShareTemplate value) {
    _template = value;
    notifyListeners();
  }

  void setBackground(ShareBackground value) {
    _background = value;
    notifyListeners();
  }

  void setPhoto(String path) {
    _photoPath = path;
    _background = ShareBackground.photo;
    notifyListeners();
  }

  set busy(bool value) {
    _busy = value;
    notifyListeners();
  }

  String get caption => background == ShareBackground.clear
      ? 'Transparent background: add it over your own photo in an Instagram story.'
      : 'Sized for Instagram ${format == ShareFormat.story ? 'Stories' : '${format.label.toLowerCase()}s'}. '
            'Works in WhatsApp, Messages and anywhere else too.';
}
