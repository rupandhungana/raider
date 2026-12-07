import 'package:flutter/material.dart';

import '../../domain/models/app_settings.dart';
import '../../shared/app_scope.dart';
import '../../shared/theme.dart';
import '../../shared/widgets/bike_picture.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';

/// First-launch welcome splash introducing Raider and letting the rider pick their bike.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  static const _highlights = [
    (
      icon: Icons.speed,
      title: 'Live ride cockpit',
      detail: 'Track speed, lean angle, distance, and 7-day totals.',
    ),
    (
      icon: Icons.navigation_outlined,
      title: 'Kathmandu navigation',
      detail: 'Motorcycle routing, turn guidance, and 45 m road claims.',
    ),
    (
      icon: Icons.shield_outlined,
      title: 'Safety and garage',
      detail: 'Crash alerts for your contact, service reminders, and fuel log.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.md, Spacing.md, Spacing.sm),
                children: [
                  const LargeTitle(
                    'Welcome to Raider',
                    subtitle: 'Ride tracking, navigation, and safety for Kathmandu.',
                  ),
                  const SizedBox(height: Spacing.md),
                  ListenableBuilder(
                    listenable: settings,
                    builder: (context, _) {
                      final current = settings.settings;
                      return InsetCard(
                        padding: const EdgeInsets.all(Spacing.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(child: BikePicture(model: current.bikeModel, height: 120)),
                            const SizedBox(height: Spacing.xs),
                            Center(
                              child: AppText(
                                current.bikeModel.detail,
                                style: TextStyles.footnote,
                                color: AppColors.secondaryLabel,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SegmentedButton<BikeModel>(
                              segments: [
                                for (final model in BikeModel.values)
                                  ButtonSegment<BikeModel>(value: model, label: Text(model.label)),
                              ],
                              selected: {current.bikeModel},
                              showSelectedIcon: false,
                              onSelectionChanged: (selection) =>
                                  settings.update((s) => s.copyWith(bikeModel: selection.first)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  const SectionHeader('Built for Every Ride'),
                  InsetList(
                    children: [
                      for (final item in _highlights)
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: 4),
                          leading: Icon(item.icon, color: context.resolve(AppColors.accent)),
                          title: AppText(item.title, style: TextStyles.body, weight: FontWeight.w600),
                          subtitle: AppText(item.detail, style: TextStyles.footnote, color: AppColors.secondaryLabel),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Spacing.md, Spacing.sm, Spacing.md, Spacing.md),
              child: CapsuleButton(
                label: 'Get Started',
                icon: Icons.arrow_forward,
                onPressed: () => settings.update((s) => s.copyWith(welcomeSeen: true)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
