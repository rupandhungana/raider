import 'package:flutter/material.dart';

import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import './settings_view_model.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const SettingsScreen());

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<SettingsViewModel>(
      create: (scope) => SettingsViewModel(settings: scope.settings),
      builder: (context, vm) => SettingsView(viewModel: vm),
    );
  }
}

class SettingsView extends StatelessWidget {
  const SettingsView({super.key, required this.viewModel});

  final SettingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    final s = vm.settings;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(Spacing.md, top + 44, Spacing.md, 60),
            children: [
              const LargeTitle('Settings'),
              const SizedBox(height: 22),
              const SectionHeader('Ride'),
              InsetList(
                children: [
                  _ValueRow(
                    label: 'Appearance',
                    value: SettingsViewModel.appearanceLabels[s.appearance]!,
                    onTap: () => _choose(context, 'Appearance', SettingsViewModel.appearanceLabels, vm.setAppearance),
                  ),
                  _ValueRow(
                    label: 'Units',
                    value: SettingsViewModel.unitLabels[s.units]!,
                    onTap: () => _choose(context, 'Units', SettingsViewModel.unitLabels, vm.setUnits),
                  ),
                  _SwitchRow(label: 'Speed effects', value: s.speedEffects, onChanged: vm.setSpeedEffects),
                ],
              ),
              const SectionFooter(
                'Speed effects adds air streaks behind the bike on the ride screen, faster the quicker you go.',
              ),
              const SizedBox(height: 22),
              const SectionHeader('Map'),
              InsetList(
                children: [
                  _ValueRow(
                    label: 'Map appearance',
                    value: SettingsViewModel.mapAppearanceLabels[s.mapAppearance]!,
                    onTap: () => _choose(
                      context,
                      'Map appearance',
                      SettingsViewModel.mapAppearanceLabels,
                      vm.setMapAppearance,
                    ),
                  ),
                ],
              ),
              const SectionFooter(
                'System follows your app theme. Light and Dark change the OpenStreetMap tile appearance.',
              ),
              const SizedBox(height: 22),
              const SectionHeader('Motorcycle'),
              InsetList(
                children: [
                  _ValueRow(
                    label: 'Model',
                    value: s.bikeModel.label,
                    onTap: () => _choose(context, 'Motorcycle', SettingsViewModel.bikeLabels, vm.setBikeModel),
                  ),
                  _ValueRow(
                    label: 'Name',
                    value: s.customBikeName.isEmpty ? 'None' : s.customBikeName,
                    onTap: () => _editBikeName(context),
                  ),
                ],
              ),
              const SectionFooter('Give your bike its own name to show it on Home and on shared rides.'),
              const SizedBox(height: 22),
              const SectionHeader('Safety'),
              InsetList(
                children: [
                  _SwitchRow(label: 'Crash detection', value: s.crashDetection, onChanged: vm.setCrashDetection),
                  _ValueRow(
                    label: 'Emergency contact',
                    value: s.hasEmergencyContact ? (s.contactName.isEmpty ? s.contactPhone : s.contactName) : 'Not set',
                    onTap: () => _editContact(context),
                  ),
                ],
              ),
              const SectionFooter(
                'After a hard impact, Raider asks if you’re OK. With no answer in 30 seconds, it texts your emergency contact your location.',
              ),
              const SizedBox(height: 22),
              const SectionHeader('Developer'),
              InsetList(
                children: [_SwitchRow(label: 'Developer mode', value: s.developerMode, onChanged: vm.setDeveloperMode)],
              ),
              const SectionFooter(
                'Adds a Simulate button to the ride screen, which rides at 45 km/h along the planned route, for trying Raider without moving.',
              ),
              const SizedBox(height: 22),
              const SectionHeader('About'),
              const InsetList(
                children: [_ValueRow(label: 'Version', value: '1.0')],
              ),
              const SectionFooter(
                '3D bike models: “Motorcycle Yamaha - MT 07 2024” by Nell_A4, “Duke 390” by 574lhyglh, and “Royal enfield classic 350” by Mansoor. CC BY 4.0: creativecommons.org/licenses/by/4.0/. Models are adjusted for orientation and display.',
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
        ],
      ),
    );
  }

  void _choose<T>(BuildContext context, String title, Map<T, String> options, ValueChanged<T> onSelected) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(title)),
            for (final entry in options.entries)
              ListTile(
                title: Text(entry.value),
                onTap: () {
                  Navigator.pop(sheet);
                  onSelected(entry.key);
                },
              ),
            ListTile(title: const Text('Cancel'), onTap: () => Navigator.pop(sheet)),
          ],
        ),
      ),
    );
  }

  Future<void> _editBikeName(BuildContext context) async {
    final name = TextEditingController(text: viewModel.settings.customBikeName);
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Bike Name'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: InputDecoration(hintText: viewModel.settings.bikeModel.label),
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              viewModel.setBikeName(name.text);
              Navigator.pop(dialog);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
  }

  Future<void> _editContact(BuildContext context) async {
    final s = viewModel.settings;
    final name = TextEditingController(text: s.contactName);
    final phone = TextEditingController(text: s.contactPhone);
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Emergency Contact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              decoration: const InputDecoration(hintText: 'Name'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: Spacing.sm),
            TextField(
              controller: phone,
              decoration: const InputDecoration(hintText: 'Phone number'),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              viewModel.setContact(name: name.text, phone: phone.text);
              Navigator.pop(dialog);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    name.dispose();
    phone.dispose();
  }
}

class _ValueRow extends StatelessWidget {
  const _ValueRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: 8),
      onTap: onTap,
      title: AppText(label, style: TextStyles.body),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText(value, style: TextStyles.body, color: AppColors.secondaryLabel, maxLines: 1),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: context.resolve(AppColors.tertiaryLabel)),
          ],
        ],
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: 4),
        title: AppText(label, style: TextStyles.body),
        trailing: Switch(value: value, onChanged: onChanged),
      ),
    );
  }
}
