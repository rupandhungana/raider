import 'package:flutter/material.dart';

import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../../shared/widgets/line_chart.dart';
import '../../shared/widgets/ride_track_map.dart';
import '../share/share_ride_screen.dart';
import './ride_detail_view_model.dart';

class RideDetailScreen extends StatelessWidget {
  const RideDetailScreen({super.key, required this.rideId});

  final String rideId;

  static Route<void> route(String rideId) => MaterialPageRoute(builder: (_) => RideDetailScreen(rideId: rideId));

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<RideDetailViewModel>(
      create: (scope) => RideDetailViewModel(rideId: rideId, rides: scope.rides, settings: scope.settings),
      builder: (context, vm) => RideDetailView(viewModel: vm),
    );
  }
}

class RideDetailView extends StatelessWidget {
  const RideDetailView({super.key, required this.viewModel});

  final RideDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final ride = viewModel.ride;
    final units = viewModel.units;
    final top = MediaQuery.paddingOf(context).top;
    if (ride == null) {
      return const Scaffold(
        body: Center(child: AppText('This ride was deleted.', style: TextStyles.body)),
      );
    }
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.zero,
            children: [
              SizedBox(
                height: 330 + top - 54,
                child: RideTrackMap(points: viewModel.track, padding: EdgeInsets.fromLTRB(36, top + 56, 36, 36)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Spacing.md, 18, Spacing.md, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: Spacing.xs),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText(formatRideDate(ride.startedAt), style: TextStyles.title2),
                          const SizedBox(height: 2),
                          AppText(
                            ride.bikeName.isEmpty ? ride.route : '${ride.bikeName} · ${ride.route}',
                            style: TextStyles.subheadline,
                            color: AppColors.secondaryLabel,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Spacing.md),
                    StatGrid(
                      stats: [
                        StatTile(
                          label: 'Distance',
                          value: formatDistance(ride.distanceKm, units),
                          unit: distanceUnit(units),
                        ),
                        StatTile(label: 'Moving time', value: formatClock(ride.moving)),
                        StatTile(label: 'Average', value: formatSpeed(ride.averageKmh, units), unit: speedUnit(units)),
                        StatTile(label: 'Top speed', value: formatSpeed(ride.topKmh, units), unit: speedUnit(units)),
                        StatTile(label: 'Max lean left', value: '${ride.maxLeanLeft}°'),
                        StatTile(label: 'Max lean right', value: '${ride.maxLeanRight}°'),
                      ],
                    ),
                    if (viewModel.speedSamples.length > 1) ...[
                      const SizedBox(height: Spacing.md),
                      _ChartCard(
                        title: 'Speed',
                        trailing: 'Top ${formatSpeed(ride.topKmh, units)} ${speedUnit(units)}',
                        chart: LineChart(values: viewModel.speedSamples, color: AppColors.accent),
                        duration: ride.moving,
                      ),
                    ],
                    if (viewModel.leanSamples.length > 1) ...[
                      const SizedBox(height: Spacing.md),
                      _ChartCard(
                        title: 'Lean',
                        trailing: '${ride.maxLeanLeft}° L · ${ride.maxLeanRight}° R',
                        chart: LineChart(values: viewModel.leanSamples, color: AppColors.orange, centered: true),
                        duration: ride.moving,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: top + 2,
            left: Spacing.md,
            child: CircleIconButton(
              icon: Icons.arrow_back,
              label: 'Back',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          Positioned(
            top: top + 2,
            right: Spacing.md,
            child: InsetCard(
              radius: 22,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ToolbarIcon(
                    icon: Icons.share,
                    label: 'Share',
                    color: AppColors.label,
                    onPressed: () => _share(context),
                  ),
                  _ToolbarIcon(
                    icon: Icons.delete_outline,
                    label: 'Delete',
                    color: AppColors.red,
                    onPressed: () => _confirmDelete(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _share(BuildContext context) =>
      Navigator.of(context).push(ShareRideScreen.route(viewModel.rideId, viewModel.summary));

  void _confirmDelete(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Delete this ride?'),
              subtitle: Text('It will be removed from your history. This can’t be undone.'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: context.resolve(AppColors.red)),
              title: const Text('Delete Ride'),
              textColor: context.resolve(AppColors.red),
              onTap: () {
                Navigator.pop(sheet);
                viewModel.delete();
                Navigator.of(context).pop();
              },
            ),
            ListTile(title: const Text('Cancel'), onTap: () => Navigator.pop(sheet)),
          ],
        ),
      ),
    );
  }
}

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({required this.icon, required this.label, required this.color, required this.onPressed});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      icon: Icon(icon, size: 20, color: context.resolve(color)),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.title, required this.trailing, required this.chart, required this.duration});

  final String title;
  final String trailing;
  final Widget chart;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final minutes = duration.inMinutes;
    return InsetCard(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 14, Spacing.md, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: AppText(title, style: TextStyles.headline)),
              AppText(trailing, style: TextStyles.subheadline, color: AppColors.secondaryLabel),
            ],
          ),
          const SizedBox(height: 10),
          chart,
          const SizedBox(height: Spacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final m in [0, minutes ~/ 3, minutes * 2 ~/ 3, minutes])
                AppText(m == minutes ? '$m min' : '$m', style: TextStyles.caption2, color: AppColors.tertiaryLabel),
            ],
          ),
        ],
      ),
    );
  }
}
