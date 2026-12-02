import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../domain/logic/ride_analysis.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/osm_map.dart';
import './chokepoints_view_model.dart';

const _defaultCenter = LatLng(27.7172, 85.3240);

class ChokepointsScreen extends StatelessWidget {
  const ChokepointsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ChokepointsScreen());

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<ChokepointsViewModel>(
      create: (scope) => ChokepointsViewModel(rides: scope.rides, places: scope.places),
      builder: (context, vm) => ChokepointsView(viewModel: vm),
    );
  }
}

class ChokepointsView extends StatelessWidget {
  const ChokepointsView({super.key, required this.viewModel});

  final ChokepointsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final spots = vm.chokepoints;
    final allSpots = vm.allChokepoints;
    final selected = vm.selected;

    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: vm.loading
          ? Stack(
              children: [
                const Center(child: CircularProgressIndicator()),
                _closeButton(context, top),
              ],
            )
          : Stack(
              children: [
                OsmMap(
                  options: _mapOptions(allSpots, vm),
                  children: [
                    MarkerLayer(
                      markers: [
                        for (var i = 0; i < spots.length; i++)
                          _chokepointMarker(
                            context,
                            spots[i],
                            selected: selected?.point == spots[i].point,
                            worst: i == 0,
                            onTap: () => vm.select(spots[i]),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  top: top + 2,
                  left: Spacing.md,
                  right: Spacing.md,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleIconButton(
                            icon: Icons.close,
                            label: 'Close',
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: Spacing.sm),
                          Expanded(
                            child: InsetCard(
                              padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: Spacing.sm),
                              child: Row(
                                children: [
                                  const Expanded(
                                    child: AppText('Chokepoints', style: TextStyles.headline, maxLines: 1),
                                  ),
                                  AppText(
                                    spots.isEmpty
                                        ? '0 spots'
                                        : '${spots.length} ${spots.length == 1 ? 'spot' : 'spots'} · ${formatSeconds(vm.totalLostSeconds)}',
                                    style: TextStyles.footnote,
                                    color: AppColors.secondaryLabel,
                                    tabular: true,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (allSpots.isNotEmpty) ...[
                        const SizedBox(height: Spacing.sm),
                        _FilterStrip(viewModel: vm),
                      ],
                    ],
                  ),
                ),
                Positioned(
                  left: Spacing.md,
                  right: Spacing.md,
                  bottom: bottom + Spacing.md,
                  child: _BottomCard(
                    viewModel: vm,
                    spots: spots,
                    selected: selected,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _closeButton(BuildContext context, double top) => Positioned(
    top: top + 2,
    left: Spacing.md,
    child: CircleIconButton(
      icon: Icons.close,
      label: 'Close',
      onPressed: () => Navigator.of(context).maybePop(),
    ),
  );

  MapOptions _mapOptions(List<Chokepoint> initialSpots, ChokepointsViewModel vm) {
    if (initialSpots.length >= 2) {
      return MapOptions(
        initialCameraFit: CameraFit.coordinates(
          coordinates: [for (final spot in initialSpots) spot.point],
          padding: const EdgeInsets.fromLTRB(48, 168, 48, 180),
          maxZoom: 16,
        ),
        onTap: (_, _) => vm.select(null),
      );
    }
    if (initialSpots.length == 1) {
      return MapOptions(
        initialCenter: initialSpots.first.point,
        initialZoom: 15,
        onTap: (_, _) => vm.select(null),
      );
    }
    return MapOptions(
      initialCenter: _defaultCenter,
      initialZoom: 13,
      onTap: (_, _) => vm.select(null),
    );
  }

  Marker _chokepointMarker(
    BuildContext context,
    Chokepoint spot, {
    required bool selected,
    required bool worst,
    required VoidCallback onTap,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final fill = selected
        ? scheme.primary
        : worst
        ? scheme.error
        : scheme.surface;
    final foreground = selected
        ? scheme.onPrimary
        : worst
        ? scheme.onError
        : scheme.onSurface;
    return Marker(
      point: spot.point,
      width: 78,
      height: 36,
      child: GestureDetector(
        onTap: onTap,
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm, vertical: 5),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(
                color: selected ? scheme.onPrimary : scheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 2)),
              ],
            ),
            child: Text(
              formatSeconds(spot.seconds),
              maxLines: 1,
              style: TextStyles.footnote.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontFeatures: TextStyles.tabular,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterStrip extends StatelessWidget {
  const _FilterStrip({required this.viewModel});

  final ChokepointsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final hours = vm.activeHours;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in ChokepointTimeFilter.values) ...[
            ChoiceChip(
              label: Text(filter.label),
              selected: vm.selectedHour == null && vm.timeFilter == filter,
              onSelected: (_) => vm.setTimeFilter(filter),
            ),
            const SizedBox(width: Spacing.xs),
          ],
          if (hours.isNotEmpty)
            PopupMenuButton<int?>(
              tooltip: 'Filter by hour',
              initialValue: vm.selectedHour,
              onSelected: vm.setHour,
              itemBuilder: (context) => [
                const PopupMenuItem<int?>(value: null, child: Text('Any hour')),
                for (final hour in hours)
                  PopupMenuItem<int?>(
                    value: hour,
                    child: Text(_hourLabel(hour)),
                  ),
              ],
              child: Chip(
                avatar: const Icon(Icons.schedule, size: 16),
                label: Text(vm.selectedHour == null ? 'Hour' : _hourLabel(vm.selectedHour!)),
                backgroundColor: vm.selectedHour == null ? null : Theme.of(context).colorScheme.primaryContainer,
              ),
            ),
        ],
      ),
    );
  }
}

class _BottomCard extends StatelessWidget {
  const _BottomCard({
    required this.viewModel,
    required this.spots,
    required this.selected,
  });

  final ChokepointsViewModel viewModel;
  final List<Chokepoint> spots;
  final Chokepoint? selected;

  @override
  Widget build(BuildContext context) {
    if (selected != null) {
      final spot = selected!;
      return InsetCard(
        padding: const EdgeInsets.all(Spacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(_spotTitle(spot), style: TextStyles.headline, maxLines: 1),
                  const SizedBox(height: Spacing.xs),
                  AppText(
                    '${formatSeconds(spot.seconds)} lost · ${spot.count} ${spot.count == 1 ? 'stop' : 'stops'}',
                    style: TextStyles.subheadline,
                    color: AppColors.label,
                    tabular: true,
                  ),
                  const SizedBox(height: 2),
                  AppText(
                    'Stopped at ${spot.times.map(formatTime).take(4).join(', ')}',
                    style: TextStyles.footnote,
                    color: AppColors.secondaryLabel,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'Clear selection',
              onPressed: () => viewModel.select(null),
            ),
          ],
        ),
      );
    }

    if (spots.isEmpty) {
      final hasAny = viewModel.allChokepoints.isNotEmpty;
      return InsetCard(
        padding: const EdgeInsets.all(Spacing.md),
        child: Row(
          children: [
            Expanded(
              child: AppText(
                hasAny
                    ? 'No chokepoint stops during ${_filterSummary(viewModel)}.'
                    : 'No chokepoints yet. Stops of 15 seconds or more appear here.',
                style: TextStyles.subheadline,
                color: AppColors.secondaryLabel,
              ),
            ),
            if (hasAny)
              TextButton(
                onPressed: viewModel.clearFilters,
                child: const AppText('Show All', style: TextStyles.subheadline, color: AppColors.accent),
              ),
          ],
        ),
      );
    }

    final worst = spots.first;
    return InsetCard(
      padding: const EdgeInsets.all(Spacing.md),
      child: InkWell(
        onTap: () => viewModel.select(worst),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    'Worst: ${_spotTitle(worst)}',
                    style: TextStyles.headline,
                    maxLines: 1,
                  ),
                  const SizedBox(height: 2),
                  AppText(
                    '${formatSeconds(worst.seconds)} lost across ${worst.count} ${worst.count == 1 ? 'stop' : 'stops'} · Tap any marker to inspect',
                    style: TextStyles.footnote,
                    color: AppColors.secondaryLabel,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

String _spotTitle(Chokepoint spot) =>
    spot.name ?? '${spot.point.latitude.toStringAsFixed(4)}, ${spot.point.longitude.toStringAsFixed(4)}';

String _hourLabel(int hour) {
  final suffix = hour < 12 ? 'AM' : 'PM';
  final h12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$h12 $suffix';
}

String _filterSummary(ChokepointsViewModel vm) {
  if (vm.selectedHour != null) return _hourLabel(vm.selectedHour!);
  return vm.timeFilter.label.toLowerCase();
}
