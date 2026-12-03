/// One fill-up in the fuel log.
class FuelEntry {
  const FuelEntry({required this.id, required this.date, required this.litres, required this.odometerKm, this.cost});

  final String id;
  final DateTime date;
  final double litres;
  final double? cost;

  /// The bike's odometer at the fill-up.
  final double odometerKm;

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date.millisecondsSinceEpoch,
    'litres': litres,
    'cost': ?cost,
    'odometerKm': odometerKm,
  };

  factory FuelEntry.fromJson(Map<String, Object?> json) => FuelEntry(
    id: json['id'] as String,
    date: DateTime.fromMillisecondsSinceEpoch((json['date'] as num).toInt()),
    litres: (json['litres'] as num).toDouble(),
    cost: (json['cost'] as num?)?.toDouble(),
    odometerKm: (json['odometerKm'] as num).toDouble(),
  );
}

/// Regular jobs, each due every [intervalKm].
enum ServiceJob {
  oil('Engine oil', 3000),
  chain('Chain clean and lube', 500),
  brakes('Brake pads check', 6000),
  tyres('Tyres check', 10000);

  const ServiceJob(this.label, this.intervalKm);

  final String label;
  final double intervalKm;
}

/// The bike's odometer, fuel log and service history.
class Garage {
  const Garage({this.odometerOffsetKm = 0, this.fuel = const [], this.lastServiceKm = const {}});

  /// Added to the distance recorded in rides to give the bike's real odometer.
  final double odometerOffsetKm;

  /// Newest first.
  final List<FuelEntry> fuel;

  /// The odometer reading when each job was last done; missing until logged once.
  final Map<ServiceJob, double> lastServiceKm;

  Garage copyWith({double? odometerOffsetKm, List<FuelEntry>? fuel, Map<ServiceJob, double>? lastServiceKm}) => Garage(
    odometerOffsetKm: odometerOffsetKm ?? this.odometerOffsetKm,
    fuel: fuel ?? this.fuel,
    lastServiceKm: lastServiceKm ?? this.lastServiceKm,
  );

  Map<String, Object?> toJson() => {
    'odometerOffsetKm': odometerOffsetKm,
    'fuel': [for (final f in fuel) f.toJson()],
    'service': {for (final e in lastServiceKm.entries) e.key.name: e.value},
  };

  factory Garage.fromJson(Map<String, Object?> json) {
    final service = (json['service'] as Map<String, Object?>?) ?? const {};
    return Garage(
      odometerOffsetKm: (json['odometerOffsetKm'] as num?)?.toDouble() ?? 0,
      fuel: [
        for (final f in (json['fuel'] as List<Object?>?) ?? const []) FuelEntry.fromJson(f as Map<String, Object?>),
      ],
      lastServiceKm: {
        for (final job in ServiceJob.values)
          if (service[job.name] is num) job: (service[job.name] as num).toDouble(),
      },
    );
  }
}
