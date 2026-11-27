import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/ai_assist_config_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../widgets/sure_icon.dart';
import 'ai_assist_settings_screen.dart';
import 'ai_receipt_scan_screen.dart';

/// Entry point shared by the "More" tab row and the import screen card.
///
/// The receipt scanner needs an enabled config *and* a vision model. Anything
/// short of that shows the same gentle, zero-network dialog and routes the user
/// to settings instead of silently doing nothing.
Future<void> openAiReceiptScan(
  BuildContext context, {
  AiAssistConfigService? configService,
}) async {
  final service = configService ?? AiAssistConfigService.instance;
  final config = await service.loadConfig();
  if (!context.mounted) return;
  if (!config.enabled) {
    await _showGateDialog(context, visionMissing: false);
    return;
  }
  // Check the configured value, not `effectiveVisionModel`: that getter falls
  // back to the text model, so with DeepSeek (visionModel = '') it is never
  // empty and this branch was dead code — the user was pushed into the scanner
  // and had an image sent to a text-only model. Leaving it blank means "text
  // classification only" (see aiSettingsVisionModelHint).
  if (config.visionModel.trim().isEmpty) {
    await _showGateDialog(context, visionMissing: true);
    return;
  }
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AiReceiptScanScreen()),
  );
}

Future<void> _showGateDialog(
  BuildContext context, {
  required bool visionMissing,
}) async {
  final l = AppLocalizations.of(context);
  final palette = SureColors.of(context).palette;
  final goSettings = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          SureIcon(
            SureIcons.shieldCheck,
            size: SureIconSize.lg,
            color: palette.info,
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(child: Text(l.aiGateDialogTitle)),
        ],
      ),
      content: Text(
        visionMissing ? l.aiGateDialogVisionMissing : l.aiGateDialogBody,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(l.aiGateDialogStayOffline),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            visionMissing
                ? l.aiGateDialogGoVisionModel
                : l.aiGateDialogGoSettings,
          ),
        ),
      ],
    ),
  );
  if (goSettings != true || !context.mounted) return;
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const AiAssistSettingsScreen()),
  );
}
