import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/database_helper.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_logo.dart';

/// Page 1 — the local-only entry point.
///
/// Replaces the forced `BackendConfigScreen` block for users who have no
/// server: the recommended card enters the offline ledger (SQLite only, no
/// network calls, no store update checks), while the secondary card keeps the
/// original "configure a server and sign in" path.
class LocalModeEntryScreen extends StatefulWidget {
  const LocalModeEntryScreen({
    super.key,
    required this.onEnterLocalMode,
    required this.onConnectServer,
    this.hasLocalData = false,
    this.initialize,
  });

  /// Called after the local database defaults are ready.
  final VoidCallback onEnterLocalMode;

  /// Called when the user picks the server path.
  final VoidCallback onConnectServer;

  /// Whether a local ledger already exists (switches the button label).
  final bool hasLocalData;

  /// Seeds the default account and categories. Overridable so tests can point at
  /// an isolated database instead of the app singleton.
  final Future<void> Function()? initialize;

  @override
  State<LocalModeEntryScreen> createState() => _LocalModeEntryScreenState();
}

class _LocalModeEntryScreenState extends State<LocalModeEntryScreen> {
  bool _initializing = false;
  bool _failed = false;

  Future<void> _enterLocalMode() async {
    if (_initializing) return;
    setState(() {
      _initializing = true;
      _failed = false;
    });
    try {
      await (widget.initialize ?? DatabaseHelper.instance.ensureV5Defaults)();
      if (!mounted) return;
      widget.onEnterLocalMode();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _initializing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: palette.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(SureSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: SureSpacing.huge),
              const Center(child: SureLogo(size: 56)),
              const SizedBox(height: SureSpacing.lg),
              Text(
                l.localModeEntryTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: SureSpacing.sm),
              Text(
                l.localModeEntrySubtitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: SureSpacing.xxl),
              if (_failed) ...[
                _ErrorBanner(
                  message: l.localModeInitFailed,
                  onRetry: _enterLocalMode,
                ),
                const SizedBox(height: SureSpacing.lg),
              ],
              SureCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SureIcon(
                          SureIcons.wallet,
                          size: SureIconSize.lg,
                          color: palette.textPrimary,
                        ),
                        const SizedBox(width: SureSpacing.md),
                        Expanded(
                          child: Text(
                            l.localModeRecommendedTitle,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        _Badge(
                          label: l.localModeRecommendedBadge,
                          color: palette.success,
                          background:
                              palette.success.withValues(alpha: 0.12),
                        ),
                      ],
                    ),
                    const SizedBox(height: SureSpacing.lg),
                    _FeatureLine(text: l.localModeFeatureImport),
                    _FeatureLine(text: l.localModeFeatureDedup),
                    _FeatureLine(text: l.localModeFeatureCategory),
                    const SizedBox(height: SureSpacing.xl),
                    SureButton(
                      label: widget.hasLocalData
                          ? l.localModeContinueButton
                          : l.localModeEnterButton,
                      onPressed: _enterLocalMode,
                      size: SureButtonSize.lg,
                      fullWidth: true,
                      loading: _initializing,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SureSpacing.lg),
              SureCard(
                elevated: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        SureIcon(
                          SureIcons.cloudCheck,
                          size: SureIconSize.lg,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: SureSpacing.md),
                        Expanded(
                          child: Text(
                            l.localModeConnectServerTitle,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: SureSpacing.sm),
                    Text(
                      l.localModeConnectServerSubtitle,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                    const SizedBox(height: SureSpacing.xl),
                    SureButton(
                      label: l.localModeConnectServerButton,
                      onPressed: widget.onConnectServer,
                      variant: SureButtonVariant.outline,
                      size: SureButtonSize.md,
                      fullWidth: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: SureSpacing.xxl),
              Text(
                l.localModePrivacyFooter,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: palette.textSubdued),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureLine extends StatelessWidget {
  const _FeatureLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: SureSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SureIcon(
              SureIcons.circleCheck,
              size: SureIconSize.sm,
              color: palette.success,
            ),
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.color,
    required this.background,
  });

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: SureTokens.weightMedium,
            ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final l = AppLocalizations.of(context);
    return SureCard(
      padding: const EdgeInsets.all(SureSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SureIcon(
            SureIcons.circleAlert,
            size: SureIconSize.sm,
            color: palette.destructive,
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: palette.destructive),
            ),
          ),
          const SizedBox(width: SureSpacing.sm),
          SureButton(
            label: l.commonTryAgain,
            onPressed: onRetry,
            variant: SureButtonVariant.outline,
            size: SureButtonSize.sm,
          ),
        ],
      ),
    );
  }
}
