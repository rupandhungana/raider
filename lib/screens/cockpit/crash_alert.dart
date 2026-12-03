import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/theme.dart';
import '../../shared/widgets/buttons.dart';

/// Full-screen "Are you OK?" after a suspected crash. Unless dismissed within
/// the countdown, it opens a text to the emergency contact with the rider's
/// location. The rider still taps Send in the messaging app.
///
/// The countdown starts when this widget is built, so it starts fresh each time it appears.
class CrashAlert extends StatefulWidget {
  const CrashAlert({
    super.key,
    required this.contactName,
    required this.contactPhone,
    required this.position,
    required this.onDismiss,
  });

  final String contactName;
  final String contactPhone;
  final LatLng? position;
  final VoidCallback onDismiss;

  static const countdown = Duration(seconds: 30);

  @override
  State<CrashAlert> createState() => _CrashAlertState();
}

class _CrashAlertState extends State<CrashAlert> {
  // Count down to a fixed deadline, so a busy or suspended app can't stretch the 30 seconds.
  late final DateTime _deadline = DateTime.now().add(CrashAlert.countdown);
  late final Timer _timer;
  int _seconds = CrashAlert.countdown.inSeconds;
  bool _texted = false;

  bool get _hasContact => widget.contactPhone.trim().isNotEmpty;
  String get _name => widget.contactName.trim().isEmpty ? 'your contact' : widget.contactName.trim();

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  void _tick() {
    final left = (_deadline.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(0, 1 << 30);
    if (left == _seconds) return;
    setState(() => _seconds = left);
    if (left == 0) {
      _timer.cancel();
      if (_hasContact && !_texted) _text();
    }
  }

  Future<void> _text() async {
    _texted = true;
    final p = widget.position;
    final where = p == null
        ? ''
        : ' My location: https://maps.google.com/?q=${p.latitude.toStringAsFixed(6)},${p.longitude.toStringAsFixed(6)}';
    final body = Uri.encodeComponent('Raider crash alert: I may have crashed on my motorcycle.$where');
    await launchUrl(Uri.parse('sms:${widget.contactPhone.trim()}&body=$body'));
  }

  Future<void> _call() => launchUrl(Uri(scheme: 'tel', path: widget.contactPhone.trim()));

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counting = _hasContact && _seconds > 0;
    final message = !_hasContact
        ? 'A possible crash was detected. Add an emergency contact in Settings so Raider can alert them.'
        : counting
        ? 'A possible crash was detected. Texting $_name your location in'
        : 'Opened a text to $_name with your location. Tap Send if you need help.';
    return ColoredBox(
      color: context.resolve(AppColors.background),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.warning_amber_rounded, size: 44, color: context.resolve(AppColors.orange)),
              const SizedBox(height: Spacing.md),
              Semantics(
                header: true,
                liveRegion: true,
                child: const AppText('Are you OK?', style: TextStyles.largeTitle, textAlign: TextAlign.center),
              ),
              const SizedBox(height: Spacing.sm),
              AppText(message, style: TextStyles.body, color: AppColors.secondaryLabel, textAlign: TextAlign.center),
              if (counting)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Spacing.md),
                  child: Text(
                    '$_seconds',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 80,
                      fontWeight: FontWeight.w600,
                      fontFeatures: TextStyles.tabular,
                      color: context.resolve(AppColors.label),
                    ),
                  ),
                ),
              const SizedBox(height: Spacing.lg),
              CapsuleButton(label: 'I’m OK', icon: Icons.check, onPressed: widget.onDismiss),
              if (_hasContact) ...[
                const SizedBox(height: 12),
                CapsuleButton(
                  label: 'Text $_name Now',
                  icon: Icons.sms,
                  background: AppColors.red,
                  onPressed: () {
                    _timer.cancel();
                    setState(() => _seconds = 0);
                    _text();
                  },
                ),
                const SizedBox(height: 12),
                CapsuleButton(
                  label: 'Call $_name',
                  icon: Icons.call,
                  background: AppColors.tertiaryFill,
                  foreground: AppColors.label,
                  onPressed: _call,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
