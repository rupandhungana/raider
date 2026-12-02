import 'package:flutter/material.dart';

import 'data/repositories/garage_repository.dart';
import 'data/repositories/map_repository.dart';
import 'domain/models/garage_models.dart';
import 'screens/garage/garage_screen.dart';
import 'screens/map/map_screen.dart';

void main() {
  runApp(const RaiderApp());
}

class RaiderApp extends StatelessWidget {
  const RaiderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Raider',
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3157D5)), useMaterial3: true),
      home: RaiderShell(garage: GarageRepository(), map: MapRepository()),
    );
  }
}

class RaiderShell extends StatefulWidget {
  const RaiderShell({super.key, required this.garage, required this.map});

  final GarageRepository garage;
  final MapRepository map;

  @override
  State<RaiderShell> createState() => _RaiderShellState();
}

class _RaiderShellState extends State<RaiderShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    widget.map.addRoute(const MapRoute(
      id: 'sample',
      name: 'Kathmandu loop',
      distanceKm: 18.4,
      averageKmh: 31.2,
      rideCount: 3,
      points: [(lat: 27.7172, lon: 85.3240), (lat: 27.7220, lon: 85.3300), (lat: 27.7280, lon: 85.3260)],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      GarageScreen(repository: widget.garage),
      MapScreen(repository: widget.map),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.garage_outlined), selectedIcon: Icon(Icons.garage), label: 'Garage'),
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Map'),
        ],
      ),
    );
  }
}
