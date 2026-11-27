import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import 'local_status_badge.dart';

/// Status pill for the optional AI assist config.
///
/// Shared by the "More" tab row, the import card and the settings app bar so all
/// three read the state from one place: neutral "off · offline" by default,
/// success with the text model once enabled.
class AiAssistStatusBadge extends StatelessWidget {
  const AiAssistStatusBadge({super.key, required this.config});

  final AiAssistConfig config;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (!config.enabled) {
      return LocalStatusBadge(
        label: l.aiStatusOffOffline,
        tone: LocalBadgeTone.neutral,
      );
    }
    return LocalStatusBadge(
      label: l.aiStatusOnModel(config.effectiveTextModel),
      tone: LocalBadgeTone.success,
    );
  }
}
