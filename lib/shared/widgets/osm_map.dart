import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/models/app_settings.dart';
import '../app_scope.dart';
import '../theme.dart';

/// Kathmandu, where the map opens before the rider's position is known.
const kathmandu = LatLng(27.7089, 85.3206);

/// An OpenStreetMap map, from the OpenStreetMap Foundation's own tile server,
/// whose renderer has the fonts for Nepali names (the Humanitarian server draws
/// them as empty boxes). In dark mode the same tiles are darkened.
class OsmMap extends StatelessWidget {
  const OsmMap({
    super.key,
    required this.options,
    this.controller,
    this.children = const [],
    this.attributionPadding = const EdgeInsets.all(Spacing.sm),
  });

  final MapOptions options;
  final MapController? controller;

  /// Layers drawn over the tiles: routes, markers.
  final List<Widget> children;

  /// Where the required credit sits, clear of anything floating over the map.
  final EdgeInsets attributionPadding;

  static const _userAgent = 'com.rupandhungana.raider';

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final mapAppearance = settings.settings.mapAppearance;
        final dark = switch (mapAppearance) {
          MapAppearance.system => Theme.of(context).brightness == Brightness.dark,
          MapAppearance.light => false,
          MapAppearance.dark => true,
        };
        return FlutterMap(
          mapController: controller,
          options: options,
          children: [
            ColoredBox(color: context.resolve(AppColors.mapLand)),
            TileLayer(
              // Keyed so switching appearance drops the old tiles instead of mixing them.
              key: ValueKey(dark),
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              maxNativeZoom: 19,
              userAgentPackageName: _userAgent,
              tileBuilder: dark ? darkModeTileBuilder : null,
            ),
            ...children,
            Align(
              alignment: Alignment.bottomLeft,
              child: Padding(
                padding: attributionPadding,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: context.resolve(AppColors.background).withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: AppText(
                    '© OpenStreetMap contributors',
                    style: const TextStyle(fontSize: 9),
                    color: AppColors.secondaryLabel,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A route drawn the way Apple Maps draws one: accent line on a light casing.
PolylineLayer routeLayer(BuildContext context, List<LatLng> points, {double width = 6}) => PolylineLayer(
  polylines: [
    Polyline(
      points: points,
      strokeWidth: width,
      color: context.resolve(AppColors.accent),
      borderStrokeWidth: 2,
      borderColor: context.resolve(AppColors.background),
    ),
  ],
);

/// The rider's position, pointing the way they're heading when [heading] is known.
Marker youMarker(BuildContext context, LatLng point, {double? heading}) => Marker(
  point: point,
  width: 34,
  height: 34,
  child: Transform.rotate(
    angle: (heading ?? 0) * 3.141592653589793 / 180,
    child: Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.resolve(AppColors.accent),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6)],
      ),
      child: heading == null ? null : const Icon(Icons.navigation, size: 14, color: Colors.white),
    ),
  ),
);

/// The destination: a chequered flag in a dark disc.
Marker flagMarker(BuildContext context, LatLng point) => Marker(
  point: point,
  width: 34,
  height: 34,
  child: Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.resolve(AppColors.label),
      border: Border.all(color: context.resolve(AppColors.background), width: 3),
    ),
    child: Icon(Icons.flag, size: 14, color: context.resolve(AppColors.background)),
  ),
);

/// Where a recorded ride started.
Marker startMarker(BuildContext context, LatLng point) => Marker(
  point: point,
  width: 18,
  height: 18,
  child: Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: context.resolve(AppColors.green),
      border: Border.all(color: context.resolve(AppColors.background), width: 3),
    ),
  ),
);
