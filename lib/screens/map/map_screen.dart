import 'package:flutter/material.dart';

import '../../data/repositories/map_repository.dart';
import '../../domain/models/garage_models.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.repository});
  final MapRepository repository;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  String _rankBy = 'longest';
  MapRoute? _selected;

  @override
  Widget build(BuildContext context) {
    final routes = widget.repository.ranked(_rankBy);
    return Scaffold(
      appBar: AppBar(title: const Text('Map'), actions: [
        PopupMenuButton<String>(
          initialValue: _rankBy,
          onSelected: (value) => setState(() => _rankBy = value),
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'longest', child: Text('Longest')),
            PopupMenuItem(value: 'fastest', child: Text('Fastest')),
            PopupMenuItem(value: 'ridden', child: Text('Most ridden')),
          ],
        ),
      ]),
      body: Column(children: [
        Expanded(flex: 3, child: Container(
          color: const Color(0xFFE8F0E7),
          child: CustomPaint(
            painter: _RoutePainter(routes, _selected),
            child: Center(child: Text('${widget.repository.claimedCells.length} claimed 45 m cells', style: const TextStyle(color: Color(0xFF687469)))),
          ),
        )),
        Expanded(flex: 2, child: routes.isEmpty
          ? const Center(child: Text('Completed rides appear here'))
          : ListView.builder(
              itemCount: routes.length,
              itemBuilder: (context, index) {
                final route = routes[index];
                return ListTile(
                  selected: identical(route, _selected),
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text(route.name),
                  subtitle: Text('${route.distanceKm.toStringAsFixed(1)} km · ${route.averageKmh.toStringAsFixed(1)} km/h · ${route.rideCount} rides'),
                  onTap: () => setState(() => _selected = route),
                );
              },
            )),
      ]),
    );
  }
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.routes, this.selected);
  final List<MapRoute> routes;
  final MapRoute? selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (routes.isEmpty) return;
    for (final route in routes) {
      if (route.points.length < 2) continue;
      final isSelected = identical(route, selected);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 6 : 3
        ..strokeCap = StrokeCap.round
        ..color = isSelected ? const Color(0xFF3157D5) : const Color(0xFF7A8A78);
      final path = Path();
      for (var i = 0; i < route.points.length; i++) {
        final point = route.points[i];
        final dx = ((point.lon - route.points.first.lon) * 9000) + size.width / 2;
        final dy = (size.height / 2) - ((point.lat - route.points.first.lat) * 9000);
        if (i == 0) path.moveTo(dx, dy); else path.lineTo(dx, dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RoutePainter oldDelegate) => true;
}
