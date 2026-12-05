import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../domain/logic/guidance.dart';
import '../../domain/logic/lean_filter.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/nav_route.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/bike_picture.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/osm_map.dart';
import '../ride_detail/ride_detail_screen.dart';
import './cockpit_view_model.dart';
import 'crash_alert.dart';

class CockpitScreen extends StatefulWidget {
  const CockpitScreen({super.key, this.trip});

  final Trip? trip;

  /// Presented as a full-screen ride session.
  static Route<void> route({Trip? trip}) => MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => CockpitScreen(trip: trip),
  );

  @override
  State<CockpitScreen> createState() => _CockpitScreenState();
}

class _CockpitScreenState extends State<CockpitScreen>
    with WidgetsBindingObserver {
  CockpitViewModel? _viewModel;

  // Keep the screen on while riding, as a handlebar-mounted phone must be.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(WakelockPlus.enable().catchError((Object _) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final vm = _viewModel;
      if (vm != null) unawaited(vm.onAppResumed());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(WakelockPlus.disable().catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<CockpitViewModel>(
      create: (scope) => CockpitViewModel(
        rides: scope.rides,
        settings: scope.settings,
        sensors: scope.sensors,
        routes: scope.routes,
        places: scope.places,
        trip: widget.trip,
      ),
      builder: (context, vm) {
        _viewModel = vm;
        return CockpitView(viewModel: vm);
      },
    );
  }
}

class CockpitView extends StatelessWidget {
  const CockpitView({super.key, required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final units = vm.settings.units;
    final padding = MediaQuery.paddingOf(context);
    final guiding = vm.trip != null;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmFinish(context);
      },
      child: Scaffold(
        backgroundColor: context.resolve(AppColors.groupedBackground),
        body: Stack(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                Spacing.md,
                padding.top + 2,
                Spacing.md,
                math.max(padding.bottom, Spacing.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.close,
                        label: 'End ride',
                        onPressed: () => _confirmFinish(context),
                      ),
                      const Spacer(),
                      _RecordingPill(elapsed: vm.elapsed, paused: vm.paused),
                      const Spacer(),
                      CircleIconButton(
                        icon: Icons.tune,
                        label: 'Ride options',
                        onPressed: () => _options(context),
                      ),
                    ],
                  ),
                  if (vm.gpsMessage != null &&
                      (vm.needsLocationRationale ||
                          vm.canOpenSettings ||
                          !(guiding && vm.position == null))) ...[
                    const SizedBox(height: Spacing.sm),
                    _GpsNotice(viewModel: vm),
                  ],
                  if (vm.needsBackgroundAccess) ...[
                    const SizedBox(height: Spacing.sm),
                    _BackgroundNotice(viewModel: vm),
                  ],
                  if (guiding) ...[
                    const SizedBox(height: Spacing.sm),
                    Expanded(flex: 6, child: _GuidedMap(viewModel: vm)),
                    const SizedBox(height: 12),
                    _SpeedAndLean(viewModel: vm),
                    const SizedBox(height: 12),
                    StatGrid(
                      stats: [
                        StatTile(
                          label: 'Remaining',
                          value: formatDistance(vm.remainingM / 1000, units),
                          unit: distanceUnit(units),
                        ),
                        StatTile(
                          label: 'Arrive',
                          value: formatTime(
                            DateTime.now().add(
                              Duration(seconds: vm.remainingS.round()),
                            ),
                          ),
                        ),
                        StatTile(
                          label: 'Ridden',
                          value: formatDistance(vm.distanceKm, units),
                          unit: distanceUnit(units),
                        ),
                        StatTile(
                          label: 'Top',
                          value: formatSpeed(vm.topKmh, units),
                          unit: speedUnit(units),
                        ),
                      ],
                    ),
                  ] else ...[
                    Expanded(
                      flex: 5,
                      child: _BigSpeed(speedKmh: vm.speedKmh, units: units),
                    ),
                    _LeanMeter(lean: vm.lean, available: vm.motionAvailable),
                    const SizedBox(height: 14),
                    StatGrid(
                      stats: [
                        StatTile(
                          label: 'Distance',
                          value: formatDistance(vm.distanceKm, units),
                          unit: distanceUnit(units),
                        ),
                        StatTile(
                          label: 'Moving',
                          value: formatClock(vm.moving),
                        ),
                        StatTile(
                          label: 'Average',
                          value: formatSpeed(vm.averageKmh, units),
                          unit: speedUnit(units),
                        ),
                        StatTile(
                          label: 'Top',
                          value: formatSpeed(vm.topKmh, units),
                          unit: speedUnit(units),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(flex: 4, child: _BikeCard(viewModel: vm)),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (vm.settings.developerMode) ...[
                        Expanded(
                          child: _PillButton(
                            label: vm.simulating
                                ? 'Sim ${CockpitViewModel.simulatedKmh.round()}'
                                : 'Simulate',
                            background: vm.simulating
                                ? AppColors.accent
                                : AppColors.tertiaryFill,
                            foreground: vm.simulating
                                ? AppColors.onAccent
                                : AppColors.label,
                            onPressed: vm.toggleSimulation,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: _PillButton(
                          label: vm.paused ? 'Resume' : 'Pause',
                          background: AppColors.tertiaryFill,
                          foreground: AppColors.label,
                          onPressed: vm.togglePause,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _PillButton(
                          label: vm.arrived ? 'Finish' : 'End Ride',
                          background: vm.arrived
                              ? AppColors.green
                              : AppColors.red,
                          foreground: AppColors.onAccent,
                          onPressed: () => _finish(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (vm.crashSuspected)
              Positioned.fill(
                child: CrashAlert(
                  contactName: vm.settings.contactName,
                  contactPhone: vm.settings.contactPhone,
                  position: vm.position,
                  onDismiss: vm.dismissCrash,
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _finish(BuildContext context) {
    final ride = viewModel.finish();
    Navigator.of(context).pushReplacement(RideDetailScreen.route(ride.id));
  }

  void _confirmFinish(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                viewModel.arrived ? 'You’ve arrived' : 'Finish ride?',
              ),
              subtitle: const Text(
                'Save this ride to your history, or discard it.',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.save_outlined),
              title: const Text('Save Ride'),
              onTap: () {
                Navigator.pop(sheet);
                _finish(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Discard Ride'),
              textColor: context.resolve(AppColors.red),
              iconColor: context.resolve(AppColors.red),
              onTap: () {
                Navigator.pop(sheet);
                viewModel.discard();
                Navigator.of(context).pop();
              },
            ),
            ListTile(
              title: const Text('Keep Riding'),
              onTap: () => Navigator.pop(sheet),
            ),
          ],
        ),
      ),
    );
  }

  void _options(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Ride Options')),
            ListTile(
              title: const Text('Set Current Lean as Upright'),
              onTap: () {
                Navigator.pop(sheet);
                viewModel.calibrate();
              },
            ),
            ListTile(
              title: Text(viewModel.paused ? 'Resume Ride' : 'Pause Ride'),
              onTap: () {
                Navigator.pop(sheet);
                viewModel.togglePause();
              },
            ),
            ListTile(
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(sheet),
            ),
          ],
        ),
      ),
    );
  }
}

class _GpsNotice extends StatelessWidget {
  const _GpsNotice({required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    if (vm.needsLocationRationale) {
      return InsetCard(
        radius: Radii.card,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 18,
              color: context.resolve(AppColors.accent),
            ),
            const SizedBox(width: Spacing.sm),
            const Expanded(
              child: AppText(
                'Raider needs location access to measure speed, distance, and your ride track.',
                style: TextStyles.footnote,
                color: AppColors.secondaryLabel,
                maxLines: 2,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(left: Spacing.sm),
              ),
              onPressed: vm.requestLocationAccess,
              child: const Text('Allow Location'),
            ),
          ],
        ),
      );
    }
    if (vm.canOpenSettings) {
      return InsetCard(
        radius: Radii.card,
        padding: const EdgeInsets.symmetric(
          horizontal: Spacing.md,
          vertical: Spacing.sm,
        ),
        child: Row(
          children: [
            Icon(
              Icons.location_disabled,
              size: 18,
              color: context.resolve(AppColors.orange),
            ),
            const SizedBox(width: Spacing.sm),
            Expanded(
              child: AppText(
                vm.permanentlyDenied
                    ? 'Location access is blocked. Open Settings to allow location for ride recording.'
                    : '${vm.gpsMessage!}. Open Settings to allow location for ride recording.',
                style: TextStyles.footnote,
                color: AppColors.secondaryLabel,
                maxLines: 2,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(left: Spacing.sm),
              ),
              onPressed: vm.openLocationSettings,
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.location_disabled,
          size: 18,
          color: context.resolve(AppColors.orange),
        ),
        const SizedBox(width: 6),
        AppText(
          vm.gpsMessage!,
          style: TextStyles.subheadline,
          color: AppColors.secondaryLabel,
        ),
      ],
    );
  }
}

/// Tells the rider why the ride may stop when the screen locks, and how to fix it.
class _BackgroundNotice extends StatelessWidget {
  const _BackgroundNotice({required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final needsSettings = viewModel.backgroundAccessNeedsSettings;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.lock_outline,
          size: 18,
          color: context.resolve(AppColors.orange),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: AppText(
            needsSettings
                ? 'Choose Always in Settings to keep recording when the screen is locked.'
                : 'Recording continues while the app is open. Allow background access to keep recording with the screen locked.',
            style: TextStyles.footnote,
            color: AppColors.secondaryLabel,
            maxLines: 2,
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.only(left: Spacing.sm),
          ),
          onPressed: viewModel.requestingBackgroundAccess
              ? null
              : viewModel.handleBackgroundAccessAction,
          child: Text(
            viewModel.requestingBackgroundAccess
                ? 'Checking...'
                : needsSettings
                ? 'Settings'
                : 'Allow',
          ),
        ),
      ],
    );
  }
}

class _BigSpeed extends StatelessWidget {
  const _BigSpeed({required this.speedKmh, required this.units});

  final double? speedKmh;
  final Units units;

  @override
  Widget build(BuildContext context) {
    final speed = speedKmh;
    return FittedBox(
      child: Semantics(
        label: speed == null
            ? 'No speed yet'
            : '${formatSpeed(speed, units)} ${speedUnit(units)}',
        excludeSemantics: true,
        child: Column(
          children: [
            Text(
              speed == null ? '–' : formatSpeed(speed, units),
              style: TextStyle(
                fontSize: 128,
                height: 1.03,
                fontWeight: FontWeight.w700,
                letterSpacing: -5,
                fontFeatures: TextStyles.tabular,
                color: context.resolve(
                  speed == null ? AppColors.tertiaryLabel : AppColors.label,
                ),
              ),
            ),
            AppText(
              speedUnit(units),
              style: TextStyles.title3,
              color: AppColors.secondaryLabel,
            ),
          ],
        ),
      ),
    );
  }
}

/// Speed, and lean with its peaks, side by side under the guidance map.
class _SpeedAndLean extends StatelessWidget {
  const _SpeedAndLean({required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final units = vm.settings.units;
    final speed = vm.speedKmh;
    return InsetCard(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 10, Spacing.md, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                speed == null ? '–' : formatSpeed(speed, units),
                style: TextStyle(
                  fontSize: 56,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -2,
                  fontFeatures: TextStyles.tabular,
                  color: context.resolve(
                    speed == null ? AppColors.tertiaryLabel : AppColors.label,
                  ),
                ),
              ),
              AppText(
                speedUnit(units),
                style: TextStyles.subheadline,
                color: AppColors.secondaryLabel,
              ),
            ],
          ),
          const SizedBox(width: Spacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: AppText(
                        'Lean',
                        style: TextStyles.footnote,
                        color: AppColors.secondaryLabel,
                      ),
                    ),
                    AppText(
                      formatLean(vm.lean),
                      style: TextStyles.headline,
                      color: AppColors.orange,
                      tabular: true,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _LeanBar(lean: vm.lean),
                const SizedBox(height: 6),
                AppText(
                  'Max ${vm.maxLeanLeft}° L · ${vm.maxLeanRight}° R',
                  style: TextStyles.caption2,
                  color: AppColors.tertiaryLabel,
                  tabular: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The route ahead on a heading-up map that follows the bike, under the next turn.
class _GuidedMap extends StatefulWidget {
  const _GuidedMap({required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  State<_GuidedMap> createState() => _GuidedMapState();
}

class _GuidedMapState extends State<_GuidedMap> {
  final _controller = MapController();
  bool _ready = false;
  bool _following = true;
  LatLng? _shown;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _follow() {
    final vm = widget.viewModel;
    final position = vm.position;
    if (!_ready || !_following || position == null || position == _shown)
      return;
    _shown = position;
    _controller.moveAndRotate(position, 17, -(vm.heading ?? 0));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final trip = vm.trip!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _follow();
    });
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: Stack(
        children: [
          Positioned.fill(
            child: OsmMap(
              controller: _controller,
              options: MapOptions(
                initialCenter:
                    vm.position ??
                    (trip.route.points.firstOrNull ?? trip.destination),
                initialZoom: 16,
                onMapReady: () {
                  _ready = true;
                  _follow();
                },
                onPositionChanged: (camera, hasGesture) {
                  if (hasGesture && _following)
                    setState(() => _following = false);
                },
              ),
              children: [
                routeLayer(context, vm.routeAhead, width: 8),
                MarkerLayer(
                  markers: [
                    flagMarker(context, trip.destination),
                    if (vm.position != null)
                      youMarker(context, vm.position!, heading: vm.heading),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            left: Spacing.sm,
            right: Spacing.sm,
            top: Spacing.sm,
            child: _TurnBanner(viewModel: vm),
          ),
          if (!_following)
            Positioned(
              right: Spacing.sm,
              bottom: Spacing.sm,
              child: CircleIconButton(
                icon: Icons.my_location,
                label: 'Follow the bike',
                color: AppColors.accent,
                onPressed: () {
                  setState(() => _following = true);
                  _shown = null;
                  _follow();
                },
              ),
            ),
        ],
      ),
    );
  }
}

IconData maneuverIcon(Maneuver maneuver) => switch (maneuver) {
  Maneuver.left || Maneuver.sharpLeft => Icons.turn_left,
  Maneuver.right || Maneuver.sharpRight => Icons.turn_right,
  Maneuver.slightLeft || Maneuver.exitLeft => Icons.turn_slight_left,
  Maneuver.slightRight || Maneuver.exitRight => Icons.turn_slight_right,
  Maneuver.uTurn => Icons.u_turn_left,
  Maneuver.roundabout => Icons.roundabout_right,
  Maneuver.merge => Icons.merge_type,
  Maneuver.arrive => Icons.flag,
  Maneuver.depart || Maneuver.straight || Maneuver.ferry => Icons.north,
};

/// The next maneuver, big enough to read at a glance from a handlebar mount.
class _TurnBanner extends StatelessWidget {
  const _TurnBanner({required this.viewModel});

  final CockpitViewModel viewModel;

  /// A following maneuver this close after the next one is previewed under the banner.
  static const _thenWithinM = 200.0;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final upcoming = vm.upcoming;
    final gpsMessage = vm.position == null ? vm.gpsMessage : null;
    final IconData icon;
    final String title;
    String? detail;
    var accented = false;
    if (vm.arrived) {
      icon = Icons.flag;
      title = 'You’ve arrived';
      detail = vm.trip!.destinationName;
      accented = true;
    } else if (vm.rerouting) {
      icon = Icons.sync;
      title = 'Finding a new route…';
    } else if (gpsMessage != null) {
      icon = Icons.location_disabled;
      title = gpsMessage;
    } else if (upcoming != null) {
      icon = maneuverIcon(upcoming.instruction.maneuver);
      final d = formatNavDistance(upcoming.distanceM, vm.settings.units);
      title = '${d.value} ${d.unit}';
      detail = upcoming.instruction.message.isEmpty
          ? null
          : upcoming.instruction.message;
      accented = true;
    } else {
      icon = Icons.north;
      title = 'Follow the route';
    }
    final then = upcoming?.then;
    final showThen =
        accented &&
        !vm.arrived &&
        then != null &&
        then.offsetM - upcoming!.instruction.offsetM < _thenWithinM;
    final ink = accented
        ? context.resolve(AppColors.onAccent)
        : context.resolve(AppColors.label);
    final soft = accented
        ? context.resolve(AppColors.onAccent).withValues(alpha: 0.85)
        : context.resolve(AppColors.secondaryLabel);

    return Semantics(
      liveRegion: true,
      header: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: accented
              ? context.resolve(AppColors.accent)
              : context.resolve(AppColors.background).withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E000000),
              blurRadius: 18,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(icon, size: 36, color: ink),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            fontFeatures: TextStyles.tabular,
                            color: ink,
                          ),
                        ),
                        if (detail != null)
                          Text(
                            detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.body.copyWith(color: soft),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (showThen)
              Container(
                color: context.resolve(AppColors.label),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    AppText(
                      'Then',
                      style: TextStyles.subheadline,
                      weight: FontWeight.w600,
                      color: AppColors.background,
                    ),
                    const SizedBox(width: Spacing.sm),
                    Icon(
                      maneuverIcon(then.maneuver),
                      size: 17,
                      color: context.resolve(AppColors.background),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BikeCard extends StatelessWidget {
  const _BikeCard({required this.viewModel});

  final CockpitViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return InsetCard(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (vm.settings.speedEffects && !vm.paused)
            _SpeedStreaks(speedKmh: vm.speedKmh ?? 0),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: AnimatedRotation(
                turns: vm.lean / 360,
                duration: const Duration(milliseconds: 250),
                child: BikePicture(model: vm.settings.bikeModel, height: 120),
              ),
            ),
          ),
          if (vm.settings.crashDetection)
            Positioned(
              left: 14,
              top: 12,
              child: Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 14,
                    color: context.resolve(AppColors.green),
                  ),
                  const SizedBox(width: Spacing.xs),
                  const AppText(
                    'Crash detection on',
                    style: TextStyles.footnote,
                    color: AppColors.secondaryLabel,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _RecordingPill extends StatelessWidget {
  const _RecordingPill({required this.elapsed, required this.paused});

  final Duration elapsed;
  final bool paused;

  @override
  Widget build(BuildContext context) {
    return InsetCard(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: SizedBox(
        height: 44,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.resolve(
                  paused ? AppColors.secondaryLabel : AppColors.red,
                ),
              ),
            ),
            const SizedBox(width: Spacing.sm),
            AppText(
              paused ? 'Paused' : formatClock(elapsed),
              style: TextStyles.headline,
              tabular: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _LeanMeter extends StatelessWidget {
  const _LeanMeter({required this.lean, required this.available});

  final double lean;
  final bool available;

  @override
  Widget build(BuildContext context) {
    return InsetCard(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 14, Spacing.md, 14),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: AppText('Lean', style: TextStyles.headline),
              ),
              AppText(
                available ? formatLean(lean) : 'No motion sensor',
                style: TextStyles.headline,
                color: AppColors.orange,
                tabular: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          _LeanBar(lean: lean),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText(
                '45° L',
                style: TextStyles.caption2,
                color: AppColors.tertiaryLabel,
              ),
              AppText(
                '0°',
                style: TextStyles.caption2,
                color: AppColors.tertiaryLabel,
              ),
              AppText(
                '45° R',
                style: TextStyles.caption2,
                color: AppColors.tertiaryLabel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LeanBar extends StatelessWidget {
  const _LeanBar({required this.lean});

  final double lean;

  static const _range = 45.0;

  @override
  Widget build(BuildContext context) {
    final orange = context.resolve(AppColors.orange);
    final clamped = lean.clamp(-_range, _range);
    return LayoutBuilder(
      builder: (context, constraints) {
        final half = constraints.maxWidth / 2;
        final width = half * clamped.abs() / _range;
        return Container(
          height: 8,
          decoration: BoxDecoration(
            color: context.resolve(AppColors.tertiaryFill),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Stack(
            children: [
              Positioned(
                left: half - 1,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 2,
                  color: context.resolve(AppColors.tertiaryLabel),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                left: clamped >= 0 ? half : half - width,
                width: width,
                top: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    color: orange,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: context.resolve(background),
        foregroundColor: context.resolve(foreground),
        padding: EdgeInsets.zero,
        shape: const StadiumBorder(),
      ),
      onPressed: onPressed,
      child: Text(
        label,
        maxLines: 1,
        style: TextStyles.headline.copyWith(color: context.resolve(foreground)),
      ),
    );
  }
}

/// Air streaks that run faster the quicker the bike goes ("Speed effects" in Settings).
class _SpeedStreaks extends StatefulWidget {
  const _SpeedStreaks({required this.speedKmh});

  final double speedKmh;

  @override
  State<_SpeedStreaks> createState() => _SpeedStreaksState();
}

class _SpeedStreaksState extends State<_SpeedStreaks>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return const SizedBox.shrink();
    final color = context.resolve(AppColors.accent);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => CustomPaint(
        painter: _StreakPainter(
          progress: _controller.value,
          speedKmh: widget.speedKmh,
          color: color,
        ),
      ),
    );
  }
}

class _StreakPainter extends CustomPainter {
  _StreakPainter({
    required this.progress,
    required this.speedKmh,
    required this.color,
  });

  final double progress;
  final double speedKmh;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final strength = ((speedKmh - 10) / 50).clamp(0.0, 1.0);
    if (strength == 0) return;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.25 * strength)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final pace = 1 + speedKmh / 20;
    for (var i = 0; i < 12; i++) {
      final seed = (i * 0.618) % 1;
      final y = size.height * (0.15 + 0.7 * ((i * 0.37) % 1));
      final length = 30 + 60 * strength * seed;
      final x =
          size.width - ((progress * pace + seed) % 1) * (size.width + length);
      canvas.drawLine(Offset(x, y), Offset(x + length, y), paint);
    }
  }

  @override
  bool shouldRepaint(_StreakPainter old) =>
      old.progress != progress || old.speedKmh != speedKmh;
}
