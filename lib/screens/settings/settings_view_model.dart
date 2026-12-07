import 'package:flutter/foundation.dart';

import '../../data/repositories/settings_repository.dart';
import '../../domain/models/app_settings.dart';

class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({required this._settings}) {
    _settings.addListener(notifyListeners);
  }

  final SettingsRepository _settings;

  AppSettings get settings => _settings.settings;

  static const appearanceLabels = {Appearance.system: 'System', Appearance.light: 'Light', Appearance.dark: 'Dark'};
  static final bikeLabels = {for (final m in BikeModel.values) m: m.label};
  static const unitLabels = {Units.metric: 'km/h, km', Units.imperial: 'mph, mi'};
  static const mapAppearanceLabels = {
    MapAppearance.system: 'System',
    MapAppearance.light: 'Light',
    MapAppearance.dark: 'Dark',
  };

  void setAppearance(Appearance value) => _settings.update((s) => s.copyWith(appearance: value));
  void setUnits(Units value) => _settings.update((s) => s.copyWith(units: value));
  void setMapAppearance(MapAppearance value) => _settings.update((s) => s.copyWith(mapAppearance: value));
  void setSpeedEffects(bool value) => _settings.update((s) => s.copyWith(speedEffects: value));
  void setCrashDetection(bool value) => _settings.update((s) => s.copyWith(crashDetection: value));
  void setBikeModel(BikeModel value) => _settings.update((s) => s.copyWith(bikeModel: value));
  void setBikeName(String value) => _settings.update((s) => s.copyWith(customBikeName: value.trim()));
  void setDeveloperMode(bool value) => _settings.update((s) => s.copyWith(developerMode: value));
  void setContact({required String name, required String phone}) =>
      _settings.update((s) => s.copyWith(contactName: name.trim(), contactPhone: phone.trim()));

  @override
  void dispose() {
    _settings.removeListener(notifyListeners);
    super.dispose();
  }
}
