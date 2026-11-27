import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../services/ai_assist_config_service.dart';
import '../services/ai_open_ai_client.dart';
import '../services/ai_payload_sanitizer.dart';
import '../services/log_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_chip.dart';
import '../widgets/sure_icon.dart';
import '../widgets/ai_assist_status_badge.dart';
import '../widgets/sure_text_field.dart';

/// Page — opt-in AI assist settings: master switch, provider presets, endpoint
/// and model names, the Keystore-backed API key, the redaction granularity and
/// a live preview of the exact outbound payload, plus an explicit connectivity
/// test. Nothing here sends a bill: only the ping from "test connection" and the
/// redacted sample the user is looking at ever leave the device.
class AiAssistSettingsScreen extends StatefulWidget {
  const AiAssistSettingsScreen({
    super.key,
    this.configService,
    this.openAiClient,
    this.categoriesLoader,
  });

  final AiAssistConfigService? configService;
  final AiOpenAiClient? openAiClient;

  /// Supplies local categories for the preview payload; defaults to the bundled
  /// built-in tree so the screen works before any bill is imported.
  final Future<List<LocalCategory>> Function()? categoriesLoader;

  @override
  State<AiAssistSettingsScreen> createState() => _AiAssistSettingsScreenState();
}

class _AiAssistSettingsScreenState extends State<AiAssistSettingsScreen> {
  late final AiAssistConfigService _configService;
  late final AiOpenAiClient _client;

  final _baseUrl = TextEditingController();
  final _textModel = TextEditingController();
  final _visionModel = TextEditingController();
  final _apiKey = TextEditingController();

  bool _loading = true;
  bool _enabled = false;
  bool _hideExactAmount = true;
  bool _showKey = false;
  bool _hasStoredKey = false;
  bool _clearStoredKey = false;
  String _maskedKey = '';
  AiProviderPreset _preset = AiProviderPreset.deepseek;
  bool _previewExpanded = false;

  bool _testing = false;
  bool _saving = false;
  String? _feedback;
  bool _feedbackOk = false;

  List<LocalCategory> _categories = const [];

  @override
  void initState() {
    super.initState();
    _configService = widget.configService ?? AiAssistConfigService.instance;
    _client = widget.openAiClient ?? AiOpenAiClient();
    unawaited(_load());
  }

  @override
  void dispose() {
    _baseUrl.dispose();
    _textModel.dispose();
    _visionModel.dispose();
    _apiKey.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final config = await _configService.loadConfig();
    final key = await _configService.loadApiKey();
    final categories = widget.categoriesLoader != null
        ? await widget.categoriesLoader!()
        : LocalCategory.builtinDefaults();
    if (!mounted) return;
    setState(() {
      _enabled = config.enabled;
      _preset = config.preset;
      _baseUrl.text = config.baseUrl;
      _textModel.text = config.textModel;
      _visionModel.text = config.visionModel;
      _hideExactAmount = !config.sendExactAmount;
      _hasStoredKey = key != null && key.trim().isNotEmpty;
      _maskedKey = AiAssistConfigService.maskApiKey(key);
      _categories = categories;
      _loading = false;
    });
  }

  AiAssistConfig _currentConfig() {
    return AiAssistConfig(
      enabled: _enabled,
      preset: _preset,
      baseUrl: _baseUrl.text.trim(),
      textModel: _textModel.text.trim(),
      visionModel: _visionModel.text.trim(),
      sendExactAmount: !_hideExactAmount,
    );
  }

  /// Typed key wins; otherwise the stored one is reused unless the user cleared.
  Future<String?> _effectiveKey() async {
    final typed = _apiKey.text.trim();
    if (typed.isNotEmpty) return typed;
    if (_clearStoredKey) return null;
    return _configService.loadApiKey();
  }

  void _applyPreset(AiProviderPreset preset) {
    setState(() {
      _preset = preset;
      if (preset == AiProviderPreset.custom) return;
      _baseUrl.text = preset.defaultBaseUrl;
      _textModel.text = preset.defaultTextModel;
      _visionModel.text = preset.defaultVisionModel;
    });
  }

  /// Any manual deviation from the preset defaults falls back to "Custom" so the
  /// highlighted chip never lies about what will be saved.
  void _syncPresetWithFields() {
    if (_preset == AiProviderPreset.custom) return;
    final matches = _baseUrl.text.trim() == _preset.defaultBaseUrl &&
        _textModel.text.trim() == _preset.defaultTextModel &&
        _visionModel.text.trim() == _preset.defaultVisionModel;
    if (!matches) setState(() => _preset = AiProviderPreset.custom);
  }

  Future<void> _testConnection() async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _feedback = null;
    });
    try {
      final key = await _effectiveKey();
      if (key == null || key.trim().isEmpty) {
        throw const AiAssistException(
          AiErrorCode.missingApiKey,
          'Missing API key',
        );
      }
      final result = await _client.testConnection(_currentConfig(), key);
      if (!mounted) return;
      setState(() {
        _feedbackOk = true;
        _feedback = AppLocalizations.of(context)
            .aiSettingsTestSuccess(result.latencyMs);
      });
    } on AiAssistException catch (e) {
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      setState(() {
        _feedbackOk = false;
        _feedback = switch (e.code) {
          AiErrorCode.unauthorized =>
            l.aiSettingsTestFailedAuth(e.statusCode ?? 401),
          AiErrorCode.timeout ||
          AiErrorCode.networkError =>
            l.aiSettingsTestFailedNetwork,
          _ => e.message,
        };
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _testing) return;
    final l = AppLocalizations.of(context);
    final config = _currentConfig();
    final typedKey = _apiKey.text.trim();
    final hasKey = typedKey.isNotEmpty ||
        (_hasStoredKey && !_clearStoredKey);

    if (_enabled) {
      // Validate before persisting so an enabled config can never be saved in a
      // state that would fail on the first real request.
      String? error;
      try {
        AiOpenAiClient.validateBaseUrl(config.effectiveBaseUrl);
      } on AiAssistException catch (e) {
        error = e.message;
      }
      error ??= config.effectiveTextModel.isEmpty ? l.aiSettingsModelNameMissing : null;
      error ??= hasKey ? null : l.aiSettingsKeyMissing;
      if (error != null) {
        setState(() {
          _feedbackOk = false;
          _feedback = error;
        });
        return;
      }
    }

    setState(() {
      _saving = true;
      _feedback = null;
    });
    try {
      await _configService.saveConfig(config);
      if (typedKey.isNotEmpty) {
        await _configService.saveApiKey(typedKey);
      } else if (_clearStoredKey) {
        await _configService.deleteApiKey();
      }
      if (!mounted) return;
      setState(() {
        _apiKey.clear();
        _clearStoredKey = false;
        _hasStoredKey = typedKey.isNotEmpty ||
            (_hasStoredKey && !_clearStoredKey);
      });
      final stored = await _configService.loadApiKey();
      if (!mounted) return;
      setState(() {
        _hasStoredKey = stored != null && stored.trim().isNotEmpty;
        _maskedKey = AiAssistConfigService.maskApiKey(stored);
        _feedbackOk = true;
        _feedback = config.enabled ? l.aiSettingsSaved : l.aiSettingsSavedOffline;
      });
    } catch (e) {
      LogService.instance.warning(
        'AiAssistSettings',
        'Saving AI settings failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _feedbackOk = false;
        _feedback = l.txDetailSaveFailed;
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.aiSettingsTitle),
        actions: [
          if (!_loading)
            Padding(
              padding: const EdgeInsets.only(right: SureSpacing.xl),
              child: Center(
                child: AiAssistStatusBadge(
                  config: _currentConfig().copyWith(enabled: _enabled),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      SureSpacing.xl,
                      SureSpacing.md,
                      SureSpacing.xl,
                      SureSpacing.huge,
                    ),
                    children: [
                      _buildPrivacyBanner(context),
                      const SizedBox(height: SureSpacing.lg),
                      _buildMasterToggle(context),
                      const SizedBox(height: SureSpacing.xl),
                      _sectionLabel(context, l.aiSettingsProviderPresets),
                      const SizedBox(height: SureSpacing.md),
                      _buildPresetChips(context),
                      const SizedBox(height: SureSpacing.lg),
                      _buildModelForm(context),
                      const SizedBox(height: SureSpacing.xl),
                      _sectionLabel(context, l.aiSettingsRedactSection),
                      const SizedBox(height: SureSpacing.md),
                      _buildRedactionCard(context),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: palette.container,
                    border:
                        Border(top: BorderSide(color: palette.borderSecondary)),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(SureSpacing.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Kept out of the scrolling list so a result is always
                          // visible right above the buttons that produced it.
                          if (_feedback != null) ...[
                            _buildFeedbackBanner(context),
                            const SizedBox(height: SureSpacing.lg),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: SureButton(
                                  label: _testing
                                      ? l.aiSettingsTesting
                                      : l.aiSettingsTestConnection,
                                  variant: SureButtonVariant.outline,
                                  onPressed: _saving ? null : _testConnection,
                                  loading: _testing,
                                ),
                              ),
                              const SizedBox(width: SureSpacing.lg),
                              Expanded(
                                flex: 14,
                                child: SureButton(
                                  label: l.aiSettingsSave,
                                  onPressed: _testing ? null : _save,
                                  loading: _saving,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final palette = SureColors.of(context).palette;
    return Text(
      text,
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: palette.textSecondary,
            fontWeight: SureTokens.weightMedium,
          ),
    );
  }

  Widget _buildPrivacyBanner(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(SureSpacing.xl),
      decoration: BoxDecoration(
        color: palette.success.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(SureTokens.radiusLg),
        border: Border.all(color: palette.success.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SureIcon(
            SureIcons.shieldCheck,
            size: SureIconSize.lg,
            color: palette.success,
          ),
          const SizedBox(width: SureSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.aiSettingsPrivacyBannerTitle,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: SureTokens.weightSemibold),
                ),
                const SizedBox(height: SureSpacing.xs),
                Text(
                  l.aiSettingsPrivacyBannerBody,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMasterToggle(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: SureSpacing.lg,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.aiSettingsMasterToggle,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: SureTokens.weightMedium),
                ),
                const SizedBox(height: 2),
                Text(
                  l.aiSettingsMasterToggleSubtitle,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: SureSpacing.md),
          Switch(
            value: _enabled,
            onChanged: (value) => setState(() => _enabled = value),
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChips(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final preset in AiProviderPreset.values) ...[
            SureChip(
              label: preset == AiProviderPreset.custom
                  ? l.aiSettingsPresetCustom
                  : preset.label,
              selected: _preset == preset,
              onSelected: (_) => _applyPreset(preset),
            ),
            const SizedBox(width: SureSpacing.md),
          ],
        ],
      ),
    );
  }

  Widget _buildModelForm(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SureTextField(
            controller: _baseUrl,
            label: l.aiSettingsBaseUrlLabel,
            hint: l.aiSettingsBaseUrlHint,
            keyboardType: TextInputType.url,
            onChanged: (_) => _syncPresetWithFields(),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _textModel,
            label: l.aiSettingsTextModelLabel,
            onChanged: (_) => _syncPresetWithFields(),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _visionModel,
            label: l.aiSettingsVisionModelLabel,
            hint: l.aiSettingsVisionModelHint,
            onChanged: (_) => _syncPresetWithFields(),
          ),
          if (_preset == AiProviderPreset.deepseek) ...[
            const SizedBox(height: SureSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SureIcon(
                  SureIcons.circleAlert,
                  size: SureIconSize.sm,
                  color: palette.warning,
                ),
                const SizedBox(width: SureSpacing.sm),
                Expanded(
                  child: Text(
                    l.aiSettingsVisionUnsupportedDeepseek,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _apiKey,
            label: l.aiSettingsApiKeyLabel,
            hint: _hasStoredKey && !_clearStoredKey ? _maskedKey : 'sk-…',
            helperText: _hasStoredKey && !_clearStoredKey
                ? '${l.aiSettingsApiKeyHelper} · $_maskedKey'
                : l.aiSettingsApiKeyHelper,
            obscureText: !_showKey,
            prefixIcon: SureIcon(
              SureIcons.keyRound,
              size: SureIconSize.md,
              color: palette.textSecondary,
            ),
            suffixIcon: _buildKeySuffix(context),
            onChanged: (_) {
              if (_clearStoredKey) setState(() => _clearStoredKey = false);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildKeySuffix(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final hasValue = _apiKey.text.isNotEmpty || _hasStoredKey;
    if (!hasValue) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: () => setState(() => _showKey = !_showKey),
          icon: SureIcon(
            _showKey ? SureIcons.eyeOff : SureIcons.eye,
            size: SureIconSize.sm,
            color: palette.textSecondary,
          ),
        ),
        TextButton(
          onPressed: () {
            _apiKey.clear();
            setState(() => _clearStoredKey = true);
          },
          child: Text(
            l.aiSettingsApiKeyClear,
            style: TextStyle(fontSize: 12, color: palette.destructive),
          ),
        ),
      ],
    );
  }

  Widget _buildRedactionCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final preview = AiPayloadSanitizer.buildPreviewPayload(
      config: _currentConfig(),
      availableCategories: _categories,
    );

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.aiSettingsHideExactAmount,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: SureTokens.weightMedium),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l.aiSettingsHideExactAmountSubtitle,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: SureSpacing.md),
              Switch(
                value: _hideExactAmount,
                onChanged: (value) => setState(() => _hideExactAmount = value),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.md),
          Divider(height: 1, color: palette.borderSecondary),
          const SizedBox(height: SureSpacing.md),
          InkWell(
            onTap: () =>
                setState(() => _previewExpanded = !_previewExpanded),
            child: Row(
              children: [
                SureIcon(
                  SureIcons.shieldCheck,
                  size: SureIconSize.sm,
                  color: palette.success,
                ),
                const SizedBox(width: SureSpacing.sm),
                Expanded(
                  child: Text(
                    l.aiSettingsPreviewTitle,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: SureTokens.weightMedium),
                  ),
                ),
                SureIcon(
                  _previewExpanded
                      ? SureIcons.chevronUp
                      : SureIcons.chevronDown,
                  size: SureIconSize.md,
                  color: palette.textSubdued,
                ),
              ],
            ),
          ),
          if (_previewExpanded) ...[
            const SizedBox(height: SureSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(SureSpacing.md),
              decoration: BoxDecoration(
                color: palette.containerInset,
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Text(
                _formatPreview(context, preview),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: SureTokens.fontMono,
                  fontSize: 12,
                  color: palette.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: SureSpacing.sm),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SureIcon(
                  SureIcons.check,
                  size: SureIconSize.xs,
                  color: palette.success,
                ),
                const SizedBox(width: SureSpacing.xs),
                Expanded(
                  child: Text(
                    l.aiSettingsPreviewExcluded,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Renders the sanitized sample as a readable multi-line JSON block. Categories
  /// are collapsed to a count so the block stays short on a 360dp screen.
  String _formatPreview(BuildContext context, Map<String, dynamic> payload) {
    final l = AppLocalizations.of(context);
    final categories = payload['categories'];
    final lines = <String>[
      for (final entry in payload.entries)
        if (entry.key != 'categories')
          '  "${entry.key}": ${_jsonLiteral(entry.value)}',
      if (categories is List)
        '  "categories": ['
            '${l.aiPreviewCategoriesCount(categories.length)}]',
    ];
    // Comma-joined rather than comma-terminated: the trailing comma made the
    // rendered sample invalid JSON.
    return '{\n${lines.join(',\n')}\n}';
  }

  static String _jsonLiteral(Object? value) {
    if (value is num || value is bool) return '$value';
    return '"${value ?? ''}"';
  }

  Widget _buildFeedbackBanner(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final color = _feedbackOk ? palette.success : palette.destructive;
    return Container(
      padding: const EdgeInsets.all(SureSpacing.lg),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SureIcon(
            _feedbackOk ? SureIcons.circleCheck : SureIcons.circleAlert,
            size: SureIconSize.sm,
            color: color,
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Text(
              _feedback!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}
