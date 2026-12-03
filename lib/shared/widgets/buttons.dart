import 'package:flutter/material.dart';

import '../theme.dart';

/// A full-width filled button for primary actions.
class CapsuleButton extends StatelessWidget {
  const CapsuleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.background = AppColors.accent,
    this.foreground = AppColors.onAccent,
    this.height = 52,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final double height;

  @override
  Widget build(BuildContext context) {
    final fg = context.resolve(foreground);
    return SizedBox(
      width: double.infinity,
      height: height,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: context.resolve(background),
          foregroundColor: fg,
          disabledBackgroundColor: context.resolve(background).withValues(alpha: 0.12),
          disabledForegroundColor: fg.withValues(alpha: 0.38),
          minimumSize: Size.fromHeight(height),
          padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: Spacing.sm)],
            Text(label, style: TextStyles.headline),
          ],
        ),
      ),
    );
  }
}

class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.label,
    this.size = 44,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, size: size * 0.45, color: context.resolve(enabled ? color : AppColors.tertiaryLabel)),
        style: IconButton.styleFrom(
          minimumSize: Size(size, size),
          maximumSize: Size(size, size),
          padding: EdgeInsets.zero,
          backgroundColor: context.resolve(AppColors.card),
          side: BorderSide(color: context.resolve(AppColors.separator)),
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}
