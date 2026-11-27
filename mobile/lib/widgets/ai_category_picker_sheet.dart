import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/local_category.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import 'sure_chip.dart';
import 'sure_icon.dart';

/// Lightweight category chooser shared by the AI review list ("改选") and the
/// receipt scan draft form. Returns the picked category, or null when dismissed.
///
/// Categories are ordered so the transaction's own direction comes first (the
/// special refund/transfer buckets always trail), mirroring the detail sheet.
Future<LocalCategory?> showAiCategoryPickerSheet(
  BuildContext context, {
  required List<LocalCategory> categories,
  required String direction,
  String? selectedId,
}) {
  return showModalBottomSheet<LocalCategory>(
    context: context,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AiCategoryPickerSheet(
      categories: categories,
      direction: direction,
      selectedId: selectedId,
    ),
  );
}

class _AiCategoryPickerSheet extends StatelessWidget {
  const _AiCategoryPickerSheet({
    required this.categories,
    required this.direction,
    this.selectedId,
  });

  final List<LocalCategory> categories;
  final String direction;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final ordered = <LocalCategory>[
      ...categories.where((c) => c.direction == direction),
      ...categories.where((c) => c.direction != direction),
    ];

    return Container(
      decoration: BoxDecoration(
        color: palette.container,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.lg,
            SureSpacing.xl,
            SureSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.txDetailModifyCategory,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: SureTokens.weightSemibold),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: SureIcon(
                      SureIcons.chevronDown,
                      size: SureIconSize.md,
                      color: palette.textSecondary,
                    ),
                    tooltip: l.commonClose,
                  ),
                ],
              ),
              const SizedBox(height: SureSpacing.md),
              Flexible(
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: SureSpacing.md,
                    runSpacing: SureSpacing.md,
                    children: [
                      for (final category in ordered)
                        SureChip(
                          label: category.name,
                          selected: category.id == selectedId,
                          onSelected: (_) => Navigator.pop(context, category),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
