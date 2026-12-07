import 'package:flutter/material.dart';

import '../../domain/logic/achievements.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/bike_picture.dart';
import '../../shared/widgets/grouped.dart';
import './garage_view_model.dart';

class GarageScreen extends StatelessWidget {
  const GarageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<GarageViewModel>(
      create: (scope) => GarageViewModel(
        garage: scope.garage,
        rides: scope.rides,
        settings: scope.settings,
      ),
      builder: (context, vm) => GarageView(viewModel: vm),
    );
  }
}

class GarageView extends StatelessWidget {
  const GarageView({super.key, required this.viewModel});

  final GarageViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final units = vm.units;
    final unit = distanceUnit(units);
    final top = MediaQuery.paddingOf(context).top;
    final economy = vm.economy;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: ListView(
        padding: EdgeInsets.fromLTRB(Spacing.md, top + 44, Spacing.md, 60),
        children: [
          LargeTitle(
            'Garage',
            subtitle:
                '${vm.settings.bikeName} · ${vm.settings.bikeModel.detail}',
          ),
          const SizedBox(height: Spacing.md),
          InsetCard(
            padding: const EdgeInsets.all(Spacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: BikePicture(model: vm.settings.bikeModel, height: 130),
                ),
                const SizedBox(height: Spacing.sm),
                const AppText(
                  'Odometer',
                  style: TextStyles.footnote,
                  color: AppColors.secondaryLabel,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      formatWholeDistance(vm.odometerKm, units),
                      style: TextStyle(
                        fontSize: 44,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -1,
                        fontFeatures: TextStyles.tabular,
                        color: context.resolve(AppColors.label),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AppText(
                      unit,
                      style: TextStyles.headline,
                      color: AppColors.secondaryLabel,
                    ),
                  ],
                ),
                AppText(
                  '${formatWholeDistance(vm.recordedKm, units)} $unit recorded in Raider.',
                  style: TextStyles.footnote,
                  color: AppColors.secondaryLabel,
                ),
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: () => _editOdometer(context),
                  child: const AppText(
                    'Set to the Bike’s Reading',
                    style: TextStyles.subheadline,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const SectionHeader('Service'),
          InsetList(
            children: [
              for (final s in vm.services)
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    8,
                    6,
                    8,
                  ),
                  title: AppText(s.job.label, style: TextStyles.body),
                  subtitle: AppText(
                    '${s.dueInKm == null
                        ? 'Not logged yet'
                        : s.overdue
                        ? 'Overdue by ${formatWholeDistance(-s.dueInKm!, units)} $unit'
                        : 'Due in ${formatWholeDistance(s.dueInKm!, units)} $unit'}'
                    ' · every ${formatWholeDistance(s.job.intervalKm, units)} $unit',
                    style: TextStyles.footnote,
                    color: s.overdue ? AppColors.red : AppColors.secondaryLabel,
                    maxLines: 1,
                  ),
                  trailing: TextButton(
                    onPressed: () => vm.markServiced(s.job),
                    child: const AppText(
                      'Done',
                      style: TextStyles.body,
                      color: AppColors.accent,
                    ),
                  ),
                ),
            ],
          ),
          const SectionFooter(
            'Tap Done after each job; Raider counts the distance to the next one.',
          ),
          const SizedBox(height: 22),
          const SectionHeader('Fuel'),
          if (vm.averageEconomy case final average?)
            InsetCard(
              padding: const EdgeInsets.all(Spacing.md),
              child: StatTile(
                label: 'Average mileage',
                value: formatEconomy(average, units),
              ),
            ),
          if (vm.averageEconomy != null) const SizedBox(height: Spacing.sm),
          InsetList(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: Spacing.md,
                  vertical: 8,
                ),
                leading: Icon(
                  Icons.local_gas_station,
                  color: context.resolve(AppColors.accent),
                ),
                title: const AppText(
                  'Add Fill-Up',
                  style: TextStyles.body,
                  color: AppColors.accent,
                ),
                onTap: () => _addFuel(context),
              ),
              for (final entry in vm.fuel)
                ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(
                    Spacing.md,
                    8,
                    6,
                    8,
                  ),
                  title: AppText(
                    formatRideDate(entry.date),
                    style: TextStyles.body,
                    maxLines: 1,
                  ),
                  subtitle: AppText(
                    '${formatFuel(entry.litres, units)}${entry.cost == null ? '' : ' · Rs ${entry.cost!.toStringAsFixed(0)}'}'
                    ' · ${formatWholeDistance(entry.odometerKm, units)} $unit',
                    style: TextStyles.footnote,
                    color: AppColors.secondaryLabel,
                    maxLines: 1,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (economy[entry.id] != null)
                        AppText(
                          formatEconomy(economy[entry.id]!, units),
                          style: TextStyles.headline,
                          tabular: true,
                        ),
                      IconButton(
                        tooltip: 'Delete fill-up',
                        onPressed: () => vm.deleteFuel(entry.id),
                        icon: const Icon(Icons.delete_outline),
                        color: context.resolve(AppColors.tertiaryLabel),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SectionFooter(
            'Fill to full each time; economy is worked out between fill-ups.',
          ),
          const SizedBox(height: 22),
          SectionHeader(
            'Achievements · ${vm.unlockedCount} of ${vm.achievements.length}',
          ),
          InsetList(
            children: [
              for (final a in vm.achievements) _AchievementRow(achievement: a),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editOdometer(BuildContext context) async {
    final vm = viewModel;
    final field = TextEditingController(
      text: formatWholeDistance(vm.odometerKm, vm.units).replaceAll(',', ''),
    );
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Odometer'),
        content: TextField(
          controller: field,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Reading in ${distanceUnit(vm.units)}',
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (vm.setOdometer(field.text)) Navigator.pop(dialog);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    field.dispose();
  }

  Future<void> _addFuel(BuildContext context) async {
    final vm = viewModel;
    final amount = TextEditingController();
    final cost = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Fill-Up'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amount,
              autofocus: true,
              decoration: InputDecoration(hintText: fuelUnit(vm.units)),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            const SizedBox(height: Spacing.sm),
            TextField(
              controller: cost,
              decoration: const InputDecoration(
                hintText: 'Cost in rupees (optional)',
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (vm.addFuel(amount.text, cost.text)) Navigator.pop(dialog);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    amount.dispose();
    cost.dispose();
  }
}

class _AchievementRow extends StatelessWidget {
  const _AchievementRow({required this.achievement});

  final Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 12, Spacing.md, 12),
      child: Row(
        children: [
          Icon(
            a.unlocked ? Icons.verified : Icons.military_tech,
            size: 24,
            color: context.resolve(
              a.unlocked ? AppColors.accent : AppColors.tertiaryLabel,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AppText(
                        a.title,
                        style: TextStyles.body,
                        weight: a.unlocked ? FontWeight.w600 : null,
                      ),
                    ),
                    AppText(
                      a.unlocked
                          ? 'Unlocked'
                          : '${(a.progress * 100).floor()}%',
                      style: TextStyles.footnote,
                      color: AppColors.secondaryLabel,
                      tabular: true,
                    ),
                  ],
                ),
                AppText(
                  a.detail,
                  style: TextStyles.footnote,
                  color: AppColors.secondaryLabel,
                ),
                if (!a.unlocked) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: a.progress,
                      minHeight: 4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
