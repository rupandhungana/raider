enum Appearance { system, light, dark }

enum Units { metric, imperial }

enum MapAppearance { system, light, dark }

/// The motorcycles Raider has a picture for.
enum BikeModel {
  mt15('MT-15', 'Yamaha · 155 cc', 'assets/bikes/mt15.png'),
  duke('Duke', 'KTM · 200 cc', null),
  bullet('Bullet', 'Royal Enfield · 350 cc', 'assets/bikes/bullet.png');

  const BikeModel(this.label, this.detail, this.image);

  final String label;
  final String detail;

  /// A studio render with a transparent background, or null to draw an icon.
  final String? image;
}

/// The rider's preferences. Immutable: change it with [copyWith].
class AppSettings {
  const AppSettings({
    this.bikeModel = BikeModel.mt15,
    this.customBikeName = '',
    this.appearance = Appearance.system,
    this.units = Units.metric,
    this.mapAppearance = MapAppearance.system,
    this.speedEffects = true,
    this.crashDetection = true,
    this.contactName = '',
    this.contactPhone = '',
    this.developerMode = false,
    this.welcomeSeen = false,
  });

  final BikeModel bikeModel;

  /// The rider's own name for the bike; the model name is shown when blank.
  final String customBikeName;
  final Appearance appearance;
  final Units units;
  final MapAppearance mapAppearance;
  final bool speedEffects;
  final bool crashDetection;
  final String contactName;
  final String contactPhone;

  /// Shows a Simulate button on the ride screen, for trying rides without moving.
  final bool developerMode;

  /// True once the rider completes the first-launch welcome screen.
  final bool welcomeSeen;

  String get bikeName => customBikeName.trim().isEmpty ? bikeModel.label : customBikeName.trim();
  String get bikeDetail => customBikeName.trim().isEmpty ? bikeModel.detail : '${bikeModel.label} · ${bikeModel.detail}';
  bool get hasEmergencyContact => contactPhone.trim().isNotEmpty;

  AppSettings copyWith({
    BikeModel? bikeModel,
    String? customBikeName,
    Appearance? appearance,
    Units? units,
    MapAppearance? mapAppearance,
    bool? speedEffects,
    bool? crashDetection,
    String? contactName,
    String? contactPhone,
    bool? developerMode,
    bool? welcomeSeen,
  }) {
    return AppSettings(
      bikeModel: bikeModel ?? this.bikeModel,
      customBikeName: customBikeName ?? this.customBikeName,
      appearance: appearance ?? this.appearance,
      units: units ?? this.units,
      mapAppearance: mapAppearance ?? this.mapAppearance,
      speedEffects: speedEffects ?? this.speedEffects,
      crashDetection: crashDetection ?? this.crashDetection,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      developerMode: developerMode ?? this.developerMode,
      welcomeSeen: welcomeSeen ?? this.welcomeSeen,
    );
  }

  Map<String, Object?> toJson() => {
    'bikeModel': bikeModel.name,
    'customBikeName': customBikeName,
    'appearance': appearance.name,
    'units': units.name,
    'mapAppearance': mapAppearance.name,
    'speedEffects': speedEffects,
    'crashDetection': crashDetection,
    'contactName': contactName,
    'contactPhone': contactPhone,
    'developerMode': developerMode,
    'welcomeSeen': welcomeSeen,
  };

  /// Reads saved settings, keeping the default for anything missing or unreadable.
  factory AppSettings.fromJson(Map<String, Object?> json) {
    const d = AppSettings();
    T pick<T extends Enum>(List<T> values, Object? name, T fallback) {
      if (name is! String) return fallback;
      for (final value in values) {
        if (value.name == name) return value;
      }
      return fallback;
    }

    String stringOrDefault(Object? value, String fallback) => value is String ? value : fallback;
    bool boolOrDefault(Object? value, bool fallback) => value is bool ? value : fallback;

    return AppSettings(
      bikeModel: pick(BikeModel.values, json['bikeModel'], d.bikeModel),
      customBikeName: stringOrDefault(json['customBikeName'], d.customBikeName),
      appearance: pick(Appearance.values, json['appearance'], d.appearance),
      units: pick(Units.values, json['units'], d.units),
      mapAppearance: pick(MapAppearance.values, json['mapAppearance'], d.mapAppearance),
      speedEffects: boolOrDefault(json['speedEffects'], d.speedEffects),
      crashDetection: boolOrDefault(json['crashDetection'], d.crashDetection),
      contactName: stringOrDefault(json['contactName'], d.contactName),
      contactPhone: stringOrDefault(json['contactPhone'], d.contactPhone),
      developerMode: boolOrDefault(json['developerMode'], d.developerMode),
      welcomeSeen: boolOrDefault(json['welcomeSeen'], d.welcomeSeen),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppSettings &&
          bikeModel == other.bikeModel &&
          customBikeName == other.customBikeName &&
          appearance == other.appearance &&
          units == other.units &&
          mapAppearance == other.mapAppearance &&
          speedEffects == other.speedEffects &&
          crashDetection == other.crashDetection &&
          contactName == other.contactName &&
          contactPhone == other.contactPhone &&
          developerMode == other.developerMode &&
          welcomeSeen == other.welcomeSeen;

  @override
  int get hashCode => Object.hash(
    bikeModel,
    customBikeName,
    appearance,
    units,
    mapAppearance,
    speedEffects,
    crashDetection,
    contactName,
    contactPhone,
    developerMode,
    welcomeSeen,
  );
}
