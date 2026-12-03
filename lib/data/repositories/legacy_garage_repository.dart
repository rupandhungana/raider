import 'package:flutter/foundation.dart';

import '../../domain/models/garage_models.dart';

class LegacyGarageRepository extends ChangeNotifier {
  double odometerOffsetKm = 0;
  final List<FuelFillUp> _fillUps = [];
  final List<ServiceReminder> _reminders = [];

  List<FuelFillUp> get fillUps => List.unmodifiable(_fillUps);
  List<ServiceReminder> get reminders => List.unmodifiable(_reminders);

  void setOdometerOffset(double km) {
    odometerOffsetKm = km;
    notifyListeners();
  }

  void addFillUp(FuelFillUp fillUp) {
    _fillUps.add(fillUp);
    _fillUps.sort((a, b) => b.odometerKm.compareTo(a.odometerKm));
    notifyListeners();
  }

  void removeFillUp(String id) {
    _fillUps.removeWhere((fillUp) => fillUp.id == id);
    notifyListeners();
  }

  void addReminder(ServiceReminder reminder) {
    _reminders.add(reminder);
    notifyListeners();
  }

  void completeReminder(String id, double odometerKm) {
    final index = _reminders.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = _reminders[index];
    _reminders[index] = ServiceReminder(
      id: current.id,
      title: current.title,
      dueAtKm: odometerKm + current.intervalKm,
      intervalKm: current.intervalKm,
      completedAtKm: odometerKm,
    );
    notifyListeners();
  }
}
