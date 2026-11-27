import 'package:flutter/material.dart';

import '../theme/sure_colors.dart';
import '../theme/sure_tokens.dart';
import 'sure_icon.dart';

/// Semantic tone of a module 1 status badge. The tones map to design-system
/// tokens so preview rows and the detail sheet never hardcode a colour:
///
/// * [neutral] — category labels and ignored zero-amount rows (never red).
/// * [info] — merchant-memory hits.
/// * [warning] — skipped duplicates and manual-edit protection.
/// * [success] — refund offsets and auto-categorized rows.
/// * [destructive] — unparsable rows only.
enum LocalBadgeTone { neutral, info, warning, success, destructive }

/// Small pill badge mirroring `BudgetCategoryRow._Badge`: the semantic colour at
/// 12% alpha for the fill and the token itself for the label and glyph.
class LocalStatusBadge extends StatelessWidget {
  const LocalStatusBadge({
    super.key,
    required this.label,
    this.tone = LocalBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final LocalBadgeTone tone;

  /// Optional Lucide icon name (use a `SureIcons` constant). Decorative: the
  /// label always carries the meaning.
  final String? icon;

  Color _color(BuildContext context) {
    final palette = SureColors.of(context).palette;
    switch (tone) {
      case LocalBadgeTone.neutral:
        return palette.textSubdued;
      case LocalBadgeTone.info:
        return palette.info;
      case LocalBadgeTone.warning:
        return palette.warning;
      case LocalBadgeTone.success:
        return palette.success;
      case LocalBadgeTone.destructive:
        return palette.destructive;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            SureIcon(icon!, size: SureIconSize.xs, color: color),
            const SizedBox(width: 3),
          ],
          // Flexible + ellipsis so a caller that caps the badge width (long
          // model names on a 360dp row) shrinks the label instead of
          // overflowing its Row.
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: SureTokens.weightMedium,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
