import 'package:flutter/material.dart';

import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';
import '../format.dart';
import '../theme.dart';

/// A ride in a list: when and how long on the left, distance on the right.
class RideRow extends StatelessWidget {
  const RideRow({super.key, required this.ride, required this.units, required this.onTap, this.showAverage = false});

  final Ride ride;
  final Units units;
  final VoidCallback onTap;

  /// History shows the average speed in the second line; Home keeps it short.
  final bool showAverage;

  @override
  Widget build(BuildContext context) {
    final detail = showAverage
        ? '${formatMinutes(ride.moving)} · avg ${formatSpeed(ride.averageKmh, units)} ${speedUnit(units)}'
        : '${ride.route} · ${formatMinutes(ride.moving)}';
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(Spacing.md, 8, 14, 8),
      minVerticalPadding: 8,
      onTap: onTap,
      title: AppText(formatRideDate(ride.startedAt), style: TextStyles.body, maxLines: 1),
      subtitle: AppText(detail, style: TextStyles.subheadline, color: AppColors.secondaryLabel, maxLines: 1),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AppText(formatDistance(ride.distanceKm, units), style: TextStyles.headline, tabular: true),
              AppText(distanceUnit(units), style: TextStyles.subheadline, color: AppColors.secondaryLabel),
            ],
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, color: context.resolve(AppColors.tertiaryLabel)),
        ],
      ),
    );
  }
}
