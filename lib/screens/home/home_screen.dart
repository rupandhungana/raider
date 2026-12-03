import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../domain/models/app_settings.dart';
import '../../shared/app_scope.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/bike_picture.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/ride_row.dart';
import '../cockpit/cockpit_screen.dart';
import '../ride_detail/ride_detail_screen.dart';
import '../settings/settings_screen.dart';
import './home_view_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<HomeViewModel>(
      create: (scope) => HomeViewModel(rides: scope.rides, settings: scope.settings),
      builder: (context, vm) => HomeView(viewModel: vm),
    );
  }
}

class HomeView extends StatelessWidget {
  const HomeView({super.key, required this.viewModel});

  final HomeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final units = vm.settings.units;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(Spacing.md, top + 44, Spacing.md, 60),
            children: [
              LargeTitle(vm.settings.bikeName, subtitle: vm.settings.bikeDetail),
              const SizedBox(height: Spacing.md),
              InsetCard(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: 10),
                child: BikePicture(model: vm.settings.bikeModel, height: 150),
              ),
              const SizedBox(height: Spacing.md),
              CapsuleButton(
                label: 'Start Ride',
                icon: Icons.play_arrow,
                onPressed: () => Navigator.of(context, rootNavigator: true).push(CockpitScreen.route()),
              ),
              const SizedBox(height: Spacing.md),
              InsetCard(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: StatTile(
                          label: 'Distance',
                          value: formatDistance(vm.totalKm, units),
                          unit: distanceUnit(units),
                          padding: const EdgeInsets.only(left: Spacing.md),
                        ),
                      ),
                      const _VerticalRule(),
                      Expanded(
                        child: StatTile(
                          label: 'Rides',
                          value: '${vm.rideCount}',
                          padding: const EdgeInsets.only(left: 12),
                        ),
                      ),
                      const _VerticalRule(),
                      Expanded(
                        child: StatTile(
                          label: 'Moving',
                          value: formatHours(vm.movingTime),
                          unit: 'h',
                          padding: const EdgeInsets.only(left: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              _WeekChart(days: vm.lastSevenDays, totalKm: vm.weekKm, units: units),
              const SizedBox(height: Spacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Spacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    const Expanded(
                      child: AppText('Recent Rides', style: TextStyles.title3, weight: FontWeight.w700),
                    ),
                    if (vm.hasMoreRides)
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: EdgeInsets.zero),
                        onPressed: () => AppScope.of(context).selectedTab.value = 2,
                        child: const AppText('See All', style: TextStyles.body, color: AppColors.accent),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Spacing.sm),
              if (vm.recent.isEmpty)
                const InsetCard(
                  padding: EdgeInsets.all(Spacing.md),
                  child: AppText(
                    'Rides you record will appear here.',
                    style: TextStyles.subheadline,
                    color: AppColors.secondaryLabel,
                  ),
                )
              else
                InsetList(
                  children: [
                    for (final ride in vm.recent)
                      RideRow(
                        ride: ride,
                        units: units,
                        onTap: () => Navigator.of(context, rootNavigator: true).push(RideDetailScreen.route(ride.id)),
                      ),
                  ],
                ),
            ],
          ),
          Positioned(
            top: top + 2,
            right: Spacing.md,
            child: CircleIconButton(
              icon: Icons.settings,
              label: 'Settings',
              onPressed: () => Navigator.of(context).push(SettingsScreen.route()),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerticalRule extends StatelessWidget {
  const _VerticalRule();

  @override
  Widget build(BuildContext context) => Container(width: 0.5, color: context.resolve(AppColors.separator));
}

/// Distance per day as bars, with today in full colour. Tap a bar for its total.
class _WeekChart extends StatefulWidget {
  const _WeekChart({required this.days, required this.totalKm, required this.units});

  final List<DayDistance> days;
  final double totalKm;
  final Units units;

  @override
  State<_WeekChart> createState() => _WeekChartState();
}

class _WeekChartState extends State<_WeekChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final units = widget.units;
    final peak = widget.days.map((d) => d.km).fold<double>(1, math.max);
    final chosen = _selected == null ? null : widget.days[_selected!];
    return InsetCard(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 14, Spacing.md, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Expanded(child: AppText('Last 7 Days', style: TextStyles.headline)),
              AppText(
                chosen == null
                    ? '${formatDistance(widget.totalKm, units)} ${distanceUnit(units)}'
                    : '${formatRideDate(chosen.day).split(',').first}: ${formatDistance(chosen.km, units)} ${distanceUnit(units)}',
                style: TextStyles.subheadline,
                color: AppColors.secondaryLabel,
                tabular: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < widget.days.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: _selected == i,
                    label:
                        '${formatRideDate(widget.days[i].day).split(',').first}, ${formatDistance(widget.days[i].km, units)} ${distanceUnit(units)}',
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _selected = _selected == i ? null : i),
                      child: _Bar(
                        fraction: widget.days[i].km / peak,
                        empty: widget.days[i].km == 0,
                        highlighted: _selected == null ? i == widget.days.length - 1 : _selected == i,
                        label: weekdayInitial(widget.days[i].day),
                        isToday: i == widget.days.length - 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.fraction,
    required this.empty,
    required this.highlighted,
    required this.label,
    required this.isToday,
  });

  final double fraction;
  final bool empty, highlighted, isToday;
  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = context.resolve(AppColors.accent);
    return Column(
      children: [
        SizedBox(
          height: 92,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 22,
              height: empty ? 4 : math.max(6, fraction * 88),
              decoration: BoxDecoration(
                color: empty ? context.resolve(AppColors.fill) : accent.withValues(alpha: highlighted ? 1 : 0.35),
                borderRadius: BorderRadius.circular(empty ? 2 : 6),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        AppText(
          label,
          style: TextStyles.caption2,
          weight: isToday ? FontWeight.w600 : null,
          color: isToday ? AppColors.label : AppColors.secondaryLabel,
        ),
      ],
    );
  }
}
