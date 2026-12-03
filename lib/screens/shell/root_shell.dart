import 'package:flutter/material.dart';

import '../../shared/app_scope.dart';
import '../garage/garage_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../navigate/navigate_screen.dart';
import '../ride_map/ride_map_screen.dart';

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  final _navigatorKeys = List.generate(5, (_) => GlobalKey<NavigatorState>());

  @override
  Widget build(BuildContext context) {
    final selectedTab = AppScope.of(context).selectedTab;
    return ValueListenableBuilder<int>(
      valueListenable: selectedTab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(
          index: index,
          children: [
            _tab(index, 0, const HomeScreen()),
            _tab(index, 1, const NavigateScreen()),
            _tab(index, 2, const HistoryScreen()),
            _tab(index, 3, const GarageScreen()),
            _tab(index, 4, const RideMapScreen()),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (index) => selectedTab.value = index,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
            NavigationDestination(
              icon: Icon(Icons.navigation_outlined),
              selectedIcon: Icon(Icons.navigation),
              label: 'Navigate',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined),
              selectedIcon: Icon(Icons.history),
              label: 'History',
            ),
            NavigationDestination(
              icon: Icon(Icons.two_wheeler_outlined),
              selectedIcon: Icon(Icons.two_wheeler),
              label: 'Garage',
            ),
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Map'),
          ],
        ),
      ),
    );
  }

  Widget _tab(int selectedIndex, int index, Widget screen) {
    final navigatorKey = _navigatorKeys[index];
    return NavigatorPopHandler<void>(
      enabled: selectedIndex == index,
      onPopWithResult: (_) => navigatorKey.currentState?.pop(),
      child: Navigator(
        key: navigatorKey,
        onGenerateRoute: (settings) => MaterialPageRoute<void>(settings: settings, builder: (_) => screen),
      ),
    );
  }
}
