import 'package:flutter/material.dart';

import '../theme.dart';

/// A shared Material card surface for grouped screen content.
class InsetCard extends StatelessWidget {
  const InsetCard({super.key, required this.child, this.padding = EdgeInsets.zero, this.radius = Radii.card});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      color: context.resolve(AppColors.card),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

/// Rows separated by inset hairlines, with none after the last row.
class InsetList extends StatelessWidget {
  const InsetList({super.key, required this.children, this.dividerIndent = Spacing.md});

  final List<Widget> children;
  final double dividerIndent;

  @override
  Widget build(BuildContext context) {
    return InsetCard(
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) HairlineDivider(indent: dividerIndent), children[i]],
        ],
      ),
    );
  }
}

class HairlineDivider extends StatelessWidget {
  const HairlineDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Container(height: 0.5, color: context.resolve(AppColors.separator)),
    );
  }
}

/// The small uppercase label above a grouped section.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 0, Spacing.md, 7),
      child: AppText(title.toUpperCase(), style: TextStyles.footnote, color: AppColors.secondaryLabel),
    );
  }
}

/// The explanatory text under a grouped section.
class SectionFooter extends StatelessWidget {
  const SectionFooter(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(Spacing.md, 7, Spacing.md, 0),
      child: AppText(text, style: TextStyles.footnote, color: AppColors.secondaryLabel),
    );
  }
}

/// A page heading with an optional subtitle.
class LargeTitle extends StatelessWidget {
  const LargeTitle(this.title, {super.key, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: Spacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: AppText(title, style: TextStyles.largeTitle)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: AppText(subtitle!, style: TextStyles.subheadline, color: AppColors.secondaryLabel),
            ),
        ],
      ),
    );
  }
}

/// A label over a value, with an optional unit.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, this.unit, this.padding = EdgeInsets.zero});

  final String label;
  final String value;
  final String? unit;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(label, style: TextStyles.footnote, color: AppColors.secondaryLabel, maxLines: 1),
          const SizedBox(height: 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: AppText(value, style: TextStyles.title2, weight: FontWeight.w600, tabular: true, maxLines: 1),
              ),
              if (unit != null && unit!.isNotEmpty) ...[
                const SizedBox(width: 3),
                AppText(unit!, style: TextStyles.subheadline, color: AppColors.secondaryLabel),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Stats laid out in rows of two, with hairlines between cells.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.stats});

  final List<StatTile> stats;

  @override
  Widget build(BuildContext context) {
    final separator = context.resolve(AppColors.separator);
    final rows = <Widget>[];
    for (var i = 0; i < stats.length; i += 2) {
      final pair = stats.sublist(i, (i + 2).clamp(0, stats.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < pair.length; j++) ...[
                if (j > 0) Container(width: 0.5, color: separator),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.md, vertical: 12),
                    child: pair[j],
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return InsetList(dividerIndent: 0, children: rows);
  }
}
