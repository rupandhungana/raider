import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/logic/ride_analysis.dart';
import '../../domain/models/app_settings.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import '../../shared/widgets/grouped.dart';
import '../chokepoints/chokepoints_screen.dart';
import './report_view_model.dart';

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  static Route<void> route() => MaterialPageRoute(fullscreenDialog: true, builder: (_) => const ReportScreen());

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<ReportViewModel>(
      create: (scope) => ReportViewModel(rides: scope.rides, settings: scope.settings, places: scope.places),
      builder: (context, vm) => ReportView(viewModel: vm),
    );
  }
}

class ReportView extends StatefulWidget {
  const ReportView({super.key, required this.viewModel, this.onOpenChokepoints});

  final ReportViewModel viewModel;
  final VoidCallback? onOpenChokepoints;

  @override
  State<ReportView> createState() => _ReportViewState();
}

class _ReportViewState extends State<ReportView> {
  final _exportButton = GlobalKey();
  bool _exporting = false;

  void _openChokepoints(BuildContext context) {
    if (widget.onOpenChokepoints != null) {
      widget.onOpenChokepoints!();
      return;
    }
    Navigator.of(context, rootNavigator: true).push(ChokepointsScreen.route());
  }

  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      final bytes = await widget.viewModel.pdf();
      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final file = File(
        '${dir.path}/Raider ride report ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.pdf',
      );
      await file.writeAsBytes(bytes, flush: true);
      final box = _exportButton.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final a = vm.analysis;
    final units = vm.units;
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: Stack(
        children: [
          if (a == null)
            const Center(child: CircularProgressIndicator())
          else
            ListView(
              padding: EdgeInsets.fromLTRB(Spacing.md, top + 60, Spacing.md, 40),
              children: [
                const LargeTitle('Ride Report', subtitle: 'When and where traffic slows you'),
                const SizedBox(height: Spacing.md),
                if (a.rides.isEmpty)
                  const InsetCard(
                    padding: EdgeInsets.all(Spacing.md),
                    child: AppText(
                      'No rides to report on yet. Rides need a GPS track of at least 0.5 km.',
                      style: TextStyles.subheadline,
                      color: AppColors.secondaryLabel,
                    ),
                  )
                else
                  ..._sections(a, units),
              ],
            ),
          Positioned(
            top: top + 2,
            left: Spacing.md,
            child: CircleIconButton(
              icon: Icons.close,
              label: 'Close',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          if (a != null && a.allChokepoints.isNotEmpty)
            Positioned(
              top: top + 2,
              right: Spacing.md,
              child: CircleIconButton(
                icon: Icons.map_outlined,
                label: 'Chokepoint map',
                onPressed: () => _openChokepoints(context),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _sections(RideAnalysis a, Units units) {
    final unit = speedUnit(units);
    String speed(double? kmh) => kmh == null ? '–' : formatSpeed(kmh, units);
    return [
      StatGrid(
        stats: [
          StatTile(label: 'Rides', value: '${a.rides.length}'),
          StatTile(label: 'Ridden', value: formatDistance(a.totalKm, units), unit: distanceUnit(units)),
          StatTile(label: 'Moving', value: formatClock(a.moving)),
          StatTile(label: 'Stopped in traffic', value: formatSeconds(a.stoppedSeconds)),
        ],
      ),
      const SizedBox(height: 22),
      const SectionHeader('Day and Night'),
      StatGrid(
        stats: [
          StatTile(label: 'By day · ${a.dayRides.length} rides', value: speed(a.dayKmh), unit: unit),
          StatTile(label: 'At night · ${a.nightRides.length} rides', value: speed(a.nightKmh), unit: unit),
        ],
      ),
      const SectionFooter('Average moving speed. Night starts at about 6:15 PM, around sunset in Kathmandu.'),
      const SizedBox(height: 22),
      const SectionHeader('Speed by Start Time'),
      InsetList(
        children: [
          for (final b in a.bands)
            ListTile(
              title: AppText(b.label, style: TextStyles.body),
              subtitle: AppText(
                '${b.hours} · ${b.rides} ${b.rides == 1 ? 'ride' : 'rides'}',
                style: TextStyles.footnote,
                color: AppColors.secondaryLabel,
              ),
              trailing: AppText(
                b.rides == 0 ? 'No rides' : '${speed(b.kmh)} $unit',
                style: TextStyles.body,
                color: b.rides == 0 ? AppColors.tertiaryLabel : AppColors.label,
                tabular: true,
              ),
            ),
        ],
      ),
      const SizedBox(height: 22),
      const SectionHeader('Chokepoints'),
      if (a.chokepoints.isEmpty)
        const InsetCard(
          padding: EdgeInsets.all(Spacing.md),
          child: AppText(
            'No stops of 15 seconds or more.',
            style: TextStyles.subheadline,
            color: AppColors.secondaryLabel,
          ),
        )
      else
        Builder(
          builder: (context) => InsetList(
            children: [
              for (final c in a.chokepoints)
                ListTile(
                  title: AppText(
                    c.name ?? '${c.point.latitude.toStringAsFixed(4)}, ${c.point.longitude.toStringAsFixed(4)}',
                    style: TextStyles.body,
                    maxLines: 1,
                  ),
                  subtitle: AppText(
                    '${c.count} ${c.count == 1 ? 'stop' : 'stops'} · ${c.times.map(formatTime).take(3).join(', ')}',
                    style: TextStyles.footnote,
                    color: AppColors.secondaryLabel,
                    maxLines: 1,
                  ),
                  trailing: AppText(formatSeconds(c.seconds), style: TextStyles.headline, tabular: true),
                ),
              ListTile(
                title: const AppText('View on Chokepoint Map', style: TextStyles.body, color: AppColors.accent),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openChokepoints(context),
              ),
            ],
          ),
        ),
      const SectionFooter('Places you stood under 5 km/h for 15 seconds or more. Stops within 150 m are grouped.'),
      if (a.excluded.isNotEmpty) ...[
        const SizedBox(height: Spacing.md),
        AppText(
          '${a.excluded.length} ${a.excluded.length == 1 ? 'ride was' : 'rides were'} left out: '
          '${a.excluded.map((e) => e.reason.toLowerCase()).toSet().join(', ')}.',
          style: TextStyles.footnote,
          color: AppColors.secondaryLabel,
        ),
      ],
      const SizedBox(height: Spacing.lg),
      CapsuleButton(
        key: _exportButton,
        label: _exporting ? 'Preparing…' : 'Share PDF Report',
        icon: Icons.picture_as_pdf_outlined,
        onPressed: _exporting ? null : _export,
      ),
    ];
  }
}
