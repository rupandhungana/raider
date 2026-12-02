class FuelFillUp {
  const FuelFillUp({required this.id, required this.at, required this.odometerKm, required this.litres, this.partial = false});

  final String id;
  final DateTime at;
  final double odometerKm;
  final double litres;
  final bool partial;
}

class ServiceReminder {
  const ServiceReminder({required this.id, required this.title, required this.dueAtKm, required this.intervalKm, required this.completedAtKm});

  final String id;
  final String title;
  final double dueAtKm;
  final double intervalKm;
  final double completedAtKm;

  double get remainingKm => dueAtKm - completedAtKm;
}

class Achievement {
  const Achievement({required this.id, required this.title, required this.description, required this.unlocked});

  final String id;
  final String title;
  final String description;
  final bool unlocked;
}

class ClaimedCell {
  const ClaimedCell(this.row, this.column);

  final int row;
  final int column;

  String get id => '$row:$column';

  @override
  bool operator ==(Object other) => other is ClaimedCell && row == other.row && column == other.column;

  @override
  int get hashCode => Object.hash(row, column);
}

class MapRoute {
  const MapRoute({required this.id, required this.name, required this.distanceKm, required this.averageKmh, required this.rideCount, required this.points});

  final String id;
  final String name;
  final double distanceKm;
  final double averageKmh;
  final int rideCount;
  final List<({double lat, double lon})> points;
}
