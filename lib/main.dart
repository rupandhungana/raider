import 'package:flutter/material.dart';

import 'data/repositories/garage_repository.dart';
import 'data/repositories/place_repository.dart';
import 'data/repositories/ride_repository.dart';
import 'data/repositories/route_repository.dart';
import 'data/repositories/sensor_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/local_store.dart';
import 'data/services/place_search_service.dart';
import 'data/services/routing_service.dart';
import 'domain/models/app_settings.dart';
import 'screens/shell/root_shell.dart';
import 'screens/welcome/welcome_screen.dart';
import 'shared/app_scope.dart';
import 'shared/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await FileLocalStore.open();
  runApp(
    RaiderApp(
      repositories: Repositories(
        rides: RideRepository(store),
        settings: SettingsRepository(store),
        garage: GarageRepository(store),
        places: PlaceRepository(PlaceSearchService()),
        routes: RouteRepository(RoutingService()),
        sensors: SensorRepository(),
      ),
    ),
  );
}

class RaiderApp extends StatefulWidget {
  const RaiderApp({super.key, required this.repositories});

  final Repositories repositories;

  @override
  State<RaiderApp> createState() => _RaiderAppState();
}

class _RaiderAppState extends State<RaiderApp> {
  final _selectedTab = ValueNotifier<int>(0);

  @override
  void dispose() {
    _selectedTab.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.repositories.settings;
    return AppScope(
      repositories: widget.repositories,
      selectedTab: _selectedTab,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => MaterialApp(
          title: 'Raider',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: switch (settings.settings.appearance) {
            Appearance.light => ThemeMode.light,
            Appearance.dark => ThemeMode.dark,
            Appearance.system => ThemeMode.system,
          },
          home: settings.settings.welcomeSeen ? const RootShell() : const WelcomeScreen(),
        ),
      ),
    );
  }
}
