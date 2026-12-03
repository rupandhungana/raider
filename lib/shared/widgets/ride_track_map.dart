import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../theme.dart';
import 'osm_map.dart';

/// A recorded ride's route, fitted to the frame, from the green start dot to the flag.
class RideTrackMap extends StatelessWidget {
  const RideTrackMap({
    super.key,
    required this.points,
    this.padding = const EdgeInsets.all(36),
    this.interactive = false,
  });

  final List<LatLng> points;
  final EdgeInsets padding;

  /// Off inside scrolling pages, so a drag scrolls the page rather than the map.
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return ColoredBox(
        color: context.resolve(AppColors.mapLand),
        child: const Center(
          child: AppText(
            'No route was recorded for this ride.',
            style: TextStyles.subheadline,
            color: AppColors.secondaryLabel,
          ),
        ),
      );
    }
    return OsmMap(
      options: MapOptions(
        initialCameraFit: CameraFit.coordinates(coordinates: points, padding: padding, maxZoom: 17),
        interactionOptions: InteractionOptions(
          flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
        ),
      ),
      children: [
        routeLayer(context, points),
        MarkerLayer(markers: [startMarker(context, points.first), flagMarker(context, points.last)]),
      ],
    );
  }
}
