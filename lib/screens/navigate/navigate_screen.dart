import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';

import '../../domain/models/nav_route.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/osm_map.dart';
import '../cockpit/cockpit_screen.dart';
import './navigate_view_model.dart';

class NavigateScreen extends StatelessWidget {
  const NavigateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<NavigateViewModel>(
      create: (scope) => NavigateViewModel(
        places: scope.places,
        routes: scope.routes,
        sensors: scope.sensors,
        settings: scope.settings,
      ),
      builder: (context, vm) => NavigateView(viewModel: vm),
    );
  }
}

class NavigateView extends StatefulWidget {
  const NavigateView({super.key, required this.viewModel});

  final NavigateViewModel viewModel;

  @override
  State<NavigateView> createState() => _NavigateViewState();
}

class _NavigateViewState extends State<NavigateView> {
  final _map = MapController();
  final _query = TextEditingController();
  final _focus = FocusNode();
  bool _mapReady = false;
  CameraRequest? _applied;

  @override
  void dispose() {
    _altHits.dispose();
    _map.dispose();
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Makes the camera move the view model asked for, once the map can take it.
  void _applyCamera(EdgeInsets padding) {
    final request = widget.viewModel.camera;
    if (!_mapReady || request == null || identical(request, _applied)) return;
    _applied = request;
    if (request.center != null) {
      _map.move(request.center!, request.zoom ?? 14);
    } else if (request.fit != null && request.fit!.length > 1) {
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: request.fit!,
          padding: padding,
          maxZoom: 17,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final padding = MediaQuery.paddingOf(context);
    const bottomOverlayGap = 12.0;
    final destination = vm.destination;
    // Keep the search field's text in step when the view model sets it (choosing a result, clearing).
    if (!_focus.hasFocus && _query.text != vm.query) _query.text = vm.query;
    final fitPadding = EdgeInsets.fromLTRB(
      40,
      padding.top + 80,
      40,
      bottomOverlayGap + 300,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _applyCamera(fitPadding);
    });
    final routes = vm.routes;
    final alternativeColor = context
        .resolve(AppColors.secondaryLabel)
        .withValues(alpha: 0.7);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: OsmMap(
              controller: _map,
              attributionPadding: const EdgeInsets.fromLTRB(
                Spacing.sm,
                0,
                0,
                bottomOverlayGap + 4,
              ),
              options: MapOptions(
                initialCenter: vm.here ?? kathmandu,
                initialZoom: 13,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                onMapReady: () {
                  _mapReady = true;
                  _applyCamera(fitPadding);
                },
                onTap: (_, _) {
                  if (vm.searchOpen) {
                    _focus.unfocus();
                    vm.endSearch();
                  }
                },
                onLongPress: (_, point) {
                  _focus.unfocus();
                  HapticFeedback.mediumImpact();
                  vm.dropPin(point);
                },
              ),
              children: [
                PolylineLayer(
                  polylines: [
                    for (var i = 0; i < routes.length; i++)
                      if (i != vm.selectedRoute)
                        Polyline(
                          points: routes[i].points,
                          strokeWidth: 5,
                          color: alternativeColor,
                          hitValue: i,
                        ),
                  ],
                  hitNotifier: _altHits,
                ),
                if (vm.route != null) routeLayer(context, vm.route!.points),
                MarkerLayer(
                  markers: [
                    if (vm.here != null) youMarker(context, vm.here!),
                    if (destination != null)
                      flagMarker(context, destination.point),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: Spacing.md,
            right: Spacing.md,
            top: padding.top + 2,
            child: Column(
              children: [
                _SearchField(viewModel: vm, controller: _query, focus: _focus),
                if (vm.searchOpen &&
                    (vm.query.trim().length >= 2 ||
                        vm.searchError != null)) ...[
                  const SizedBox(height: Spacing.sm),
                  _Results(viewModel: vm, focus: _focus),
                ],
              ],
            ),
          ),
          if (!vm.searchOpen)
            Positioned(
              left: Spacing.md,
              right: Spacing.md,
              bottom: bottomOverlayGap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (vm.here != null)
                    CircleIconButton(
                      icon: Icons.navigation,
                      label: 'Centre on my location',
                      color: AppColors.accent,
                      onPressed: vm.recenter,
                    ),
                  if (destination != null) ...[
                    const SizedBox(height: 12),
                    _TripCard(viewModel: vm),
                  ],
                  if (destination == null &&
                      vm.locationState != LocationState.ready &&
                      vm.locationState != LocationState.pending) ...[
                    const SizedBox(height: 12),
                    _LocationNotice(viewModel: vm),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  // Tapping a grey alternative route selects it.
  late final LayerHitNotifier<int> _altHits = ValueNotifier(null)
    ..addListener(() {
      final hit = _altHits.value?.hitValues.firstOrNull;
      if (hit != null) widget.viewModel.selectRoute(hit);
    });
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.viewModel,
    required this.controller,
    required this.focus,
  });

  final NavigateViewModel viewModel;
  final TextEditingController controller;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return InsetCard(
      radius: 24,
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            const SizedBox(width: Spacing.md),
            Icon(
              Icons.search,
              size: 20,
              color: context.resolve(AppColors.secondaryLabel),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focus,
                decoration: InputDecoration(
                  hintText: 'Search or paste a maps link',
                  hintStyle: TextStyles.body.copyWith(
                    color: context.resolve(AppColors.secondaryLabel),
                  ),
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                style: TextStyles.body.copyWith(
                  color: context.resolve(AppColors.label),
                ),
                onTap: vm.beginSearch,
                onChanged: vm.updateQuery,
                textInputAction: TextInputAction.search,
                autocorrect: false,
              ),
            ),
            if (vm.searching && !vm.searchOpen)
              const Padding(
                padding: EdgeInsets.only(right: Spacing.md),
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            if (vm.searchOpen)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.only(right: Spacing.md),
                ),
                onPressed: () {
                  focus.unfocus();
                  vm.endSearch();
                },
                child: const Text('Cancel'),
              ),
          ],
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.viewModel, required this.focus});

  final NavigateViewModel viewModel;
  final FocusNode focus;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final results = vm.results;
    Widget message(String text) => Padding(
      padding: const EdgeInsets.all(Spacing.md),
      child: AppText(
        text,
        style: TextStyles.subheadline,
        color: AppColors.secondaryLabel,
      ),
    );
    return InsetCard(
      radius: Radii.card,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: vm.searchError != null
            ? message(vm.searchError!)
            : results.isEmpty
            ? (vm.searching
                  ? const Padding(
                      padding: EdgeInsets.all(Spacing.md),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : message('No places found'))
            : ListView.separated(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: results.length,
                separatorBuilder: (_, _) => const HairlineDivider(indent: 52),
                itemBuilder: (context, i) {
                  final place = results[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(
                      Spacing.md,
                      8,
                      Spacing.md,
                      8,
                    ),
                    leading: Icon(
                      Icons.place,
                      color: context.resolve(AppColors.secondaryLabel),
                    ),
                    title: AppText(
                      place.name,
                      style: TextStyles.body,
                      maxLines: 1,
                    ),
                    subtitle: AppText(
                      place.address,
                      style: TextStyles.subheadline,
                      color: AppColors.secondaryLabel,
                      maxLines: 1,
                    ),
                    trailing: place.distanceKm == null
                        ? null
                        : AppText(
                            '${formatDistance(place.distanceKm!, vm.units)} ${distanceUnit(vm.units)}',
                            style: TextStyles.footnote,
                            color: AppColors.secondaryLabel,
                          ),
                    onTap: () {
                      focus.unfocus();
                      vm.choose(place);
                    },
                  );
                },
              ),
      ),
    );
  }
}

class _LocationNotice extends StatelessWidget {
  const _LocationNotice({required this.viewModel});

  final NavigateViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final off = vm.locationState == LocationState.off;
    final String message;
    final String actionLabel;
    final VoidCallback onAction;
    if (off) {
      message =
          'Location Services are off. Turn them on in Settings to plan routes from where you are.';
      actionLabel = 'Open Settings';
      onAction = vm.openLocationSettings;
    } else if (vm.needsLocationRationale) {
      message =
          'Raider uses your location to show where you are and plan routes from your position.';
      actionLabel = 'Allow Location';
      onAction = vm.requestLocationAccess;
    } else {
      message = vm.permanentlyDenied
          ? 'Location access is blocked. Open Settings to allow location for route planning.'
          : 'Location access was denied. Open Settings to allow location for route planning.';
      actionLabel = 'Open Settings';
      onAction = vm.openLocationSettings;
    }
    return InsetCard(
      radius: Radii.card,
      padding: const EdgeInsets.all(Spacing.md),
      child: Row(
        children: [
          Icon(
            vm.needsLocationRationale
                ? Icons.location_on_outlined
                : Icons.location_disabled,
            color: context.resolve(
              vm.needsLocationRationale ? AppColors.accent : AppColors.orange,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppText(
              message,
              style: TextStyles.subheadline,
              color: AppColors.secondaryLabel,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.only(left: Spacing.sm),
            ),
            onPressed: onAction,
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.viewModel});

  final NavigateViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final place = vm.destination!;
    final route = vm.route;
    final arriveAt = route == null
        ? null
        : formatTime(
            DateTime.now().add(Duration(seconds: route.durationS.round())),
          ).split(' ');
    return InsetCard(
      radius: Radii.sheet,
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      place.name,
                      style: TextStyles.headline,
                      maxLines: 1,
                    ),
                    const SizedBox(height: 2),
                    AppText(
                      place.address,
                      style: TextStyles.subheadline,
                      color: AppColors.secondaryLabel,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Close trip',
                onPressed: vm.clearDestination,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<RouteStyle>(
              segments: [
                for (final style in RouteStyle.values)
                  ButtonSegment<RouteStyle>(
                    value: style,
                    label: Text(style.label),
                  ),
              ],
              selected: {vm.style},
              showSelectedIcon: false,
              onSelectionChanged: (selection) => vm.setStyle(selection.first),
            ),
          ),
          const SizedBox(height: Spacing.md),
          if (route != null && arriveAt != null) ...[
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Time',
                    value: formatTravelTime(route.durationS),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Distance',
                    value: formatDistance(route.lengthM / 1000, vm.units),
                    unit: distanceUnit(vm.units),
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Arrive',
                    value: arriveAt.first,
                    unit: arriveAt.last,
                  ),
                ),
              ],
            ),
            if (vm.routes.length > 1) ...[
              const SizedBox(height: 12),
              _RouteChoices(viewModel: vm),
            ],
          ] else if (vm.routing)
            const SizedBox(
              height: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: Spacing.sm),
                  AppText(
                    'Finding routes…',
                    style: TextStyles.subheadline,
                    color: AppColors.secondaryLabel,
                  ),
                ],
              ),
            )
          else if (vm.routeError != null)
            Row(
              children: [
                Expanded(
                  child: AppText(
                    vm.routeError!,
                    style: TextStyles.subheadline,
                    color: AppColors.secondaryLabel,
                  ),
                ),
                TextButton(onPressed: vm.retry, child: const Text('Try Again')),
              ],
            )
          else
            const AppText(
              'Waiting for your location to plan a route.',
              style: TextStyles.subheadline,
              color: AppColors.secondaryLabel,
            ),
          const SizedBox(height: Spacing.md),
          CapsuleButton(
            label: 'Start Ride',
            icon: Icons.play_arrow,
            onPressed: vm.trip == null
                ? null
                : () => Navigator.of(
                    context,
                    rootNavigator: true,
                  ).push(CockpitScreen.route(trip: vm.trip)),
          ),
        ],
      ),
    );
  }
}

/// One chip per route, with its riding time, for picking an alternative.
class _RouteChoices extends StatelessWidget {
  const _RouteChoices({required this.viewModel});

  final NavigateViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return Row(
      children: [
        for (var i = 0; i < vm.routes.length; i++) ...[
          if (i > 0) const SizedBox(width: Spacing.sm),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(36),
                padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
                backgroundColor: context.resolve(
                  i == vm.selectedRoute
                      ? AppColors.accent
                      : AppColors.tertiaryFill,
                ),
                foregroundColor: context.resolve(
                  i == vm.selectedRoute ? AppColors.onAccent : AppColors.label,
                ),
              ),
              onPressed: () => vm.selectRoute(i),
              child: AppText(
                formatTravelTime(vm.routes[i].durationS),
                style: TextStyles.subheadline,
                weight: FontWeight.w600,
                color: i == vm.selectedRoute
                    ? AppColors.onAccent
                    : AppColors.label,
                tabular: true,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
