import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../domain/logic/claims.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/osm_map.dart';
import '../ride_detail/ride_detail_screen.dart';
import './ride_map_view_model.dart';

class RideMapScreen extends StatelessWidget {
  const RideMapScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<RideMapViewModel>(
      create: (scope) => RideMapViewModel(rides: scope.rides, settings: scope.settings),
      builder: (context, vm) => RideMapView(viewModel: vm),
    );
  }
}

class RideMapView extends StatefulWidget {
  const RideMapView({super.key, required this.viewModel});

  final RideMapViewModel viewModel;

  @override
  State<RideMapView> createState() => _RideMapViewState();
}

class _RideMapViewState extends State<RideMapView> {
  final _map = MapController();
  bool _ready = false;
  int _fitted = -1;

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  void _fit() {
    final vm = widget.viewModel;
    if (!_ready || _fitted == vm.focusRevision || vm.focus.length < 2) return;
    _fitted = vm.focusRevision;
    _map.fitCamera(CameraFit.coordinates(coordinates: vm.focus, padding: const EdgeInsets.all(40), maxZoom: 17));
  }

  void _openDetail(BuildContext context, String rideId) {
    Navigator.of(context, rootNavigator: true).push(RideDetailScreen.route(rideId));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final units = vm.units;
    final top = MediaQuery.paddingOf(context).top;
    final accent = context.resolve(AppColors.accent);
    final selectedRide = vm.selectedRide;
    final selectedPoints = vm.selected == null ? null : vm.lines[vm.selected];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fit();
    });
    final ranked = vm.top;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 60),
        children: [
          SizedBox(
            height: 380 + top - 54,
            child: Stack(
              fit: StackFit.expand,
              children: [
                OsmMap(
                  controller: _map,
                  options: MapOptions(
                    initialCenter: vm.focus.isEmpty ? kathmandu : vm.focus.first,
                    initialZoom: 13,
                    initialCameraFit: vm.focus.length > 1
                        ? CameraFit.coordinates(
                            coordinates: vm.focus,
                            padding: EdgeInsets.fromLTRB(40, top + 20, 40, 40),
                            maxZoom: 17,
                          )
                        : null,
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                    ),
                    onMapReady: () {
                      _ready = true;
                      _fitted = vm.focusRevision;
                    },
                  ),
                  children: [
                    if (vm.showClaimGrid)
                      PolygonLayer(
                        polygons: [
                          for (final box in vm.claimedCellPolygons)
                            Polygon(
                              points: box,
                              color: accent.withValues(alpha: 0.25),
                              borderColor: accent.withValues(alpha: 0.65),
                              borderStrokeWidth: 1,
                            ),
                        ],
                      ),
                    PolylineLayer(
                      polylines: [
                        for (final entry in vm.lines.entries)
                          if (entry.key != vm.selected)
                            Polyline(
                              points: entry.value,
                              strokeWidth: vm.selected == null ? 4 : 3,
                              color: accent.withValues(alpha: vm.selected == null ? 0.8 : 0.25),
                            ),
                      ],
                    ),
                    if (selectedPoints != null && selectedPoints.length > 1) ...[
                      routeLayer(context, selectedPoints),
                      MarkerLayer(
                        markers: [
                          startMarker(context, selectedPoints.first),
                          flagMarker(context, selectedPoints.last),
                        ],
                      ),
                    ],
                  ],
                ),
                if (vm.lines.isEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(Spacing.lg),
                          child: InsetCard(
                            padding: const EdgeInsets.all(Spacing.md),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.map_outlined, color: context.resolve(AppColors.accent)),
                                const SizedBox(height: Spacing.xs),
                                const AppText('No Roads Claimed Yet', style: TextStyles.title3),
                                const SizedBox(height: Spacing.xs),
                                const AppText(
                                  'Every road you ride is painted here. Start a ride from Home.',
                                  style: TextStyles.subheadline,
                                  color: AppColors.secondaryLabel,
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (vm.lines.isNotEmpty)
                  Positioned(
                    top: top + Spacing.sm,
                    right: Spacing.md,
                    child: Column(
                      children: [
                        CircleIconButton(
                          icon: vm.showClaimGrid ? Icons.grid_on : Icons.grid_off,
                          label: 'Toggle 45 m grid',
                          color: vm.showClaimGrid ? AppColors.accent : AppColors.label,
                          onPressed: vm.toggleClaimGrid,
                        ),
                        if (vm.selected != null) ...[
                          const SizedBox(height: Spacing.sm),
                          CircleIconButton(
                            icon: Icons.fit_screen,
                            label: 'Show all roads',
                            onPressed: vm.clearSelection,
                          ),
                        ],
                      ],
                    ),
                  ),
                if (selectedRide != null)
                  Positioned(
                    right: Spacing.sm,
                    bottom: Spacing.sm,
                    child: InsetCard(
                      radius: 14,
                      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 170),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppText(selectedRide.route, style: TextStyles.footnote, weight: FontWeight.w600, maxLines: 1),
                                AppText(
                                  '${formatDistance(selectedRide.distanceKm, units)} ${distanceUnit(units)}'
                                  ' · ${formatSpeed(selectedRide.averageKmh, units)} ${speedUnit(units)}',
                                  style: TextStyles.caption2,
                                  color: AppColors.secondaryLabel,
                                  tabular: true,
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Spacing.sm),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: () => _openDetail(context, selectedRide.id),
                            child: const AppText(
                              'Details',
                              style: TextStyles.footnote,
                              weight: FontWeight.w600,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Spacing.md, 18, Spacing.md, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const LargeTitle('Map', subtitle: 'The roads you’ve ridden'),
                const SizedBox(height: Spacing.md),
                StatGrid(
                  stats: [
                    StatTile(
                      label: 'Road claimed',
                      value: formatDistance(vm.claimedKm, units),
                      unit: distanceUnit(units),
                    ),
                    StatTile(label: '45 m cells', value: '${vm.claimedCellCount}'),
                    StatTile(label: 'Rides on the map', value: '${vm.tracks.length}'),
                    StatTile(label: 'Unique routes', value: '${vm.uniqueRouteCount}'),
                  ],
                ),
                const SectionFooter('Each 45 m road cell counts once, however often you ride it.'),
                const SizedBox(height: 22),
                const SectionHeader('Top Routes'),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<RouteRanking>(
                    segments: [
                      for (final ranking in RouteRanking.values)
                        ButtonSegment<RouteRanking>(value: ranking, label: Text(ranking.label)),
                    ],
                    selected: {vm.ranking},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) => vm.setRanking(selection.first),
                  ),
                ),
                const SizedBox(height: 12),
                if (ranked.isEmpty)
                  const InsetCard(
                    padding: EdgeInsets.all(Spacing.md),
                    child: AppText(
                      'Your best routes will be ranked here.',
                      style: TextStyles.subheadline,
                      color: AppColors.secondaryLabel,
                    ),
                  )
                else
                  InsetList(
                    children: [
                      for (var i = 0; i < ranked.length; i++)
                        ListTile(
                          contentPadding: const EdgeInsets.fromLTRB(Spacing.md, 8, 4, 8),
                          selected: vm.selected == ranked[i].ride.id,
                          selectedTileColor: context.resolve(AppColors.tertiaryFill),
                          onTap: () => vm.select(ranked[i].ride.id),
                          leading: AppText(
                            '${i + 1}',
                            style: TextStyles.headline,
                            color: vm.selected == ranked[i].ride.id ? AppColors.accent : AppColors.tertiaryLabel,
                            tabular: true,
                          ),
                          title: AppText(ranked[i].ride.route, style: TextStyles.body, maxLines: 1),
                          subtitle: AppText(
                            '${formatSpeed(ranked[i].ride.averageKmh, units)} ${speedUnit(units)} avg'
                            '${ranked[i].timesRidden > 1 ? ' · ridden ${ranked[i].timesRidden} times' : ''}',
                            style: TextStyles.footnote,
                            color: AppColors.secondaryLabel,
                            maxLines: 1,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppText(
                                '${formatDistance(ranked[i].ride.distanceKm, units)} ${distanceUnit(units)}',
                                style: TextStyles.headline,
                                tabular: true,
                              ),
                              IconButton(
                                tooltip: 'Open ride',
                                icon: const Icon(Icons.chevron_right),
                                onPressed: () => _openDetail(context, ranked[i].ride.id),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                const SectionFooter('Tap a route to highlight and fit it on the map, or open ride details.'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
