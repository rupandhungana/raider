import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../shared/theme.dart';
import '../../shared/view_model_scope.dart';
import '../../shared/widgets/buttons.dart';
import './share_ride_view_model.dart';
import 'share_card.dart';

class ShareRideScreen extends StatelessWidget {
  const ShareRideScreen({super.key, required this.rideId, required this.summary});

  final String rideId;
  final String summary;

  static Route<void> route(String rideId, String summary) => MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => ShareRideScreen(rideId: rideId, summary: summary),
  );

  @override
  Widget build(BuildContext context) {
    return ViewModelScope<ShareRideViewModel>(
      create: (scope) =>
          ShareRideViewModel(rideId: rideId, summary: summary, rides: scope.rides, settings: scope.settings),
      builder: (context, vm) => ShareRideView(viewModel: vm),
    );
  }
}

class ShareRideView extends StatefulWidget {
  const ShareRideView({super.key, required this.viewModel});

  final ShareRideViewModel viewModel;

  @override
  State<ShareRideView> createState() => _ShareRideViewState();
}

class _ShareRideViewState extends State<ShareRideView> {
  final _card = GlobalKey();
  final _shareButton = GlobalKey();

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked != null) widget.viewModel.setPhoto(picked.path);
  }

  void _chooseBackground(ShareBackground value) {
    if (value == ShareBackground.photo && widget.viewModel.photoPath == null) {
      _pickPhoto();
    } else {
      widget.viewModel.setBackground(value);
    }
  }

  /// Renders the card at 3x (1080 wide) and opens the share sheet.
  Future<void> _share() async {
    final vm = widget.viewModel;
    vm.busy = true;
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/raider-ride-${vm.rideId}.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: vm.summary,
          sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } on Exception catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Couldn’t Share the Ride'),
          content: Text('$e'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('OK'))],
        ),
      );
    } finally {
      vm.busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final ride = vm.ride;
    final top = MediaQuery.paddingOf(context).top;
    if (ride == null) {
      return const Scaffold(
        body: Center(child: AppText('This ride was deleted.', style: TextStyles.body)),
      );
    }
    final size = vm.format.size;
    return Scaffold(
      backgroundColor: context.resolve(AppColors.groupedBackground),
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(Spacing.md, top + 60, Spacing.md, 40),
            children: [
              _Chips<ShareFormat>(
                label: 'Shape',
                options: ShareFormat.values,
                labelOf: (f) => f.label,
                selected: vm.format,
                onSelect: vm.setFormat,
              ),
              const SizedBox(height: Spacing.md),
              _Chips<ShareTemplate>(
                label: 'Layout',
                options: ShareTemplate.values,
                labelOf: (t) => t.label,
                selected: vm.template,
                onSelect: vm.setTemplate,
              ),
              const SizedBox(height: Spacing.md),
              _Chips<ShareBackground>(
                label: 'Background',
                options: ShareBackground.values,
                labelOf: (b) => b.label,
                selected: vm.background,
                onSelect: _chooseBackground,
              ),
              if (vm.background == ShareBackground.photo)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    style: TextButton.styleFrom(padding: const EdgeInsets.only(top: Spacing.sm)),
                    onPressed: _pickPhoto,
                    child: const AppText('Change Photo', style: TextStyles.subheadline, color: AppColors.accent),
                  ),
                ),
              const SizedBox(height: Spacing.lg),
              Center(
                child: Semantics(
                  image: true,
                  label: 'Preview of the ride image',
                  child: Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      // Stands in for a photo behind the transparent sticker; not part of the image.
                      color: vm.background == ShareBackground.clear ? const Color(0xFF5B6472) : null,
                      borderRadius: BorderRadius.circular(Radii.card),
                      boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 24, offset: Offset(0, 6))],
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final scale = (constraints.maxWidth / size.width).clamp(0.0, 1.0);
                        return SizedBox(
                          width: size.width * scale,
                          height: size.height * scale,
                          child: FittedBox(
                            child: RepaintBoundary(
                              key: _card,
                              child: ShareCard(
                                ride: ride,
                                points: vm.points,
                                units: vm.units,
                                bikeModel: vm.bikeModel,
                                format: vm.format,
                                template: vm.template,
                                background: vm.background,
                                photoPath: vm.photoPath,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Spacing.md),
              AppText(
                vm.caption,
                style: TextStyles.footnote,
                color: AppColors.secondaryLabel,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Spacing.md),
              CapsuleButton(
                key: _shareButton,
                label: vm.busy ? 'Preparing…' : 'Share',
                icon: Icons.share,
                onPressed: vm.busy ? null : _share,
              ),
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
          Positioned(
            top: top + 12,
            left: 0,
            right: 0,
            child: const IgnorePointer(
              child: AppText('Share Ride', style: TextStyles.headline, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chips<T> extends StatelessWidget {
  const _Chips({
    required this.label,
    required this.options,
    required this.labelOf,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final List<T> options;
  final String Function(T) labelOf;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: Spacing.xs, bottom: Spacing.sm),
          child: AppText(label.toUpperCase(), style: TextStyles.footnote, color: AppColors.secondaryLabel),
        ),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            for (final option in options)
              ChoiceChip(
                label: Text(labelOf(option)),
                selected: option == selected,
                onSelected: (_) => onSelect(option),
              ),
          ],
        ),
      ],
    );
  }
}
