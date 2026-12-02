import 'package:flutter/foundation.dart';

import '../../domain/logic/map_logic.dart';
import '../../domain/models/garage_models.dart';

class MapRepository extends ChangeNotifier {
  final Set<ClaimedCell> _claimed = {};
  final List<MapRoute> _routes = [];

  Set<ClaimedCell> get claimedCells => Set.unmodifiable(_claimed);
  List<MapRoute> get routes => List.unmodifiable(_routes);

  void claimPoints(List<({double lat, double lon})> points) {
    final before = _claimed.length;
    _claimed.addAll(claimUniqueCells(points));
    if (_claimed.length != before) notifyListeners();
  }

  void addRoute(MapRoute route) {
    _routes.add(route);
    claimPoints(route.points);
  }

  List<MapRoute> ranked(String rankBy) => rankRoutes(_routes, rankBy);
}
