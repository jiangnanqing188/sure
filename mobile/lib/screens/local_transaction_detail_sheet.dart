import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'dart:async';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../models/offline_transaction.dart';
import '../providers/privacy_provider.dart';
import '../services/ai_assist_config_service.dart';
import '../services/ai_category_suggestion_service.dart';
import '../services/log_service.dart';
import '../services/merchant_normalizer.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../widgets/local_status_badge.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_chip.dart';
import '../widgets/sure_icon.dart';

/// Opens page 5 (transaction detail + category change). Returns `true` when the
/// category/notes were saved so callers can refresh their aggregates.
Future<bool?> showLocalTransactionDetailSheet(
  BuildContext context, {
  required OfflineTransaction transaction,
  WechatImportService? importService,
  AiAssistConfigService? aiConfigService,
  AiCategorySuggestionService? aiSuggestionService,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => LocalTransactionDetailSheet(
      transaction: transaction,
      importService: importService,
      aiConfigService: aiConfigService,
      aiSuggestionService: aiSuggestionService,
    ),
  );
}

/// Page 5 — bottom sheet showing the full WeChat record, the category picker and
/// the "remember this merchant" switch (on by default).
class LocalTransactionDetailSheet extends StatefulWidget {
  const LocalTransactionDetailSheet({
    super.key,
    required this.transaction,
    this.importService,
    this.aiConfigService,
    this.aiSuggestionService,
  });

  final OfflineTransaction transaction;
  final WechatImportService? importService;

  /// Injectable for tests: the AI card never renders without an enabled config
  /// and a suggestion, so a test that cannot stub these two could only ever
  /// cover the "AI off" branch.
  final AiAssistConfigService? aiConfigService;
  final AiCategorySuggestionService? aiSuggestionService;

  @override
  State<LocalTransactionDetailSheet> createState() =>
      _LocalTransactionDetailSheetState();
}

class _LocalTransactionDetailSheetState
    extends State<LocalTransactionDetailSheet> {
  late final WechatImportService _service;
  late final AiAssistConfigService _aiConfigService;
  late final AiCategorySuggestionService _aiSuggestions;
  late OfflineTransaction _tx;
  List<LocalCategory> _categories = const [];
  String? _selectedCategoryId;
  bool _rememberMerchant = true;
  bool _saving = false;
  bool _saveFailed = false;
  bool _loadingCategories = true;
  bool _aiEnabled = false;
  bool _aiLoading = false;
  String? _aiError;
  AiCategorySuggestion? _aiSuggestion;

  @override
  void initState() {
    super.initState();
    _service = widget.importService ?? WechatImportService();
    _aiConfigService = widget.aiConfigService ?? AiAssistConfigService.instance;
    _aiSuggestions = widget.aiSuggestionService ?? AiCategorySuggestionService();
    _tx = widget.transaction;
    _selectedCategoryId = _tx.categoryId;
    _loadCategories();
    unawaited(_loadAiState());
  }

  Future<void> _loadCategories() async {
    try {
      final categories = await _service.getLocalCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _loadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCategories = false);
    }
  }

  LocalCategory? get _selectedCategory {
    for (final category in _categories) {
      if (category.id == _selectedCategoryId) return category;
    }
    return null;
  }

  String? get _normalizedMerchant =>
      MerchantNormalizer.normalize(_tx.merchantName ?? _tx.name);

  Future<void> _loadAiState() async {
    final config = await _aiConfigService.loadConfig();
    if (!mounted) return;
    setState(() => _aiEnabled = config.enabled);
  }

  /// AI is only offered when it is enabled, the transaction is not manually
  /// locked and it is still unclassified. Any of those fails closed: no request,
  /// no card.
  bool get _canOfferAi =>
      _aiEnabled && !_tx.hasAnyUserModification && !_tx.isCategoryLocked;

  Future<void> _requestAiSuggestion() async {
    if (_aiLoading) return;
    setState(() {
      _aiLoading = true;
      _aiError = null;
    });
    try {
      final suggestion = await _aiSuggestions.suggestForTransaction(_tx);
      if (!mounted) return;
      setState(() => _aiSuggestion = suggestion);
    } on AiAssistException catch (e) {
      if (!mounted) return;
      setState(() => _aiError = e.message);
    } catch (e) {
      LogService.instance.warning(
        'LocalTransactionDetail',
        'AI suggestion failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(
        () => _aiError = AppLocalizations.of(context).aiDetailFetchFailed,
      );
    } finally {
      if (mounted) setState(() => _aiLoading = false);
    }
  }

  Future<void> _adoptAiSuggestion({required bool remember}) async {
    final suggestion = _aiSuggestion;
    if (suggestion == null || _saving) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final updated = await _aiSuggestions.acceptSuggestion(
        transactionId: _tx.localId,
        categoryId: suggestion.suggestedCategoryId,
        rememberMerchant: remember && _normalizedMerchant != null,
      );
      if (!mounted) return;
      setState(() => _tx = updated);
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            remember
                ? l.aiDetailAdoptedSnack(
                    updated.categoryName ?? suggestion.suggestedCategoryName,
                    updated.merchantName ?? updated.name,
                  )
                : l.txDetailSaved(
                    updated.categoryName ?? suggestion.suggestedCategoryName,
                  ),
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      LogService.instance.warning(
        'LocalTransactionDetail',
        'Adopting AI suggestion failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  Future<void> _save() async {
    final category = _selectedCategory;
    if (category == null || _saving) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final updated = await _service.updateTransactionCategoryAndDetails(
        localId: _tx.localId,
        newCategory: category,
        rememberMerchant: _rememberMerchant && _normalizedMerchant != null,
      );
      if (!mounted) return;
      setState(() => _tx = updated);
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final maxHeight = MediaQuery.of(context).size.height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: palette.container,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: SureSpacing.md),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.borderPrimary,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                SureSpacing.xl,
                SureSpacing.md,
                SureSpacing.md,
                0,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.txDetailTitle,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: SureIcon(
                      SureIcons.chevronDown,
                      size: SureIconSize.md,
                      color: palette.textSecondary,
                    ),
                    tooltip: l.commonClose,
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(
                  SureSpacing.xl,
                  SureSpacing.md,
                  SureSpacing.xl,
                  SureSpacing.xl,
                ),
                children: [
                  _buildHeader(context),
                  if (_tx.isReconciledDuplicate) ...[
                    const SizedBox(height: SureSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(SureSpacing.md),
                      decoration: BoxDecoration(
                        color: palette.success.withValues(alpha: 0.12),
                        borderRadius:
                            BorderRadius.circular(SureTokens.radiusMd),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SureIcon(
                            SureIcons.circleCheck,
                            size: SureIconSize.sm,
                            color: palette.success,
                          ),
                          const SizedBox(width: SureSpacing.sm),
                          Expanded(
                            child: Text(
                              _tx.reconciledReason ??
                                  '已与微信绑卡消费关联去重（总支出只计一次）',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: palette.success,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: SureSpacing.xl),
                  _buildDetails(context),
                  if (_canOfferAi) ...[
                    const SizedBox(height: SureSpacing.lg),
                    _buildAiSuggestionSection(context),
                  ],
                  const SizedBox(height: SureSpacing.xl),
                  Divider(height: 1, color: palette.borderSecondary),
                  const SizedBox(height: SureSpacing.xl),
                  Text(
                    l.txDetailModifyCategory,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: SureSpacing.md),
                  if (_loadingCategories)
                    const Center(child: CircularProgressIndicator())
                  else
                    _buildCategoryPicker(context),
                  const SizedBox(height: SureSpacing.xl),
                  _buildRememberCard(context),
                  if (_saveFailed) ...[
                    const SizedBox(height: SureSpacing.md),
                    Text(
                      l.txDetailSaveFailed,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: palette.destructive),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: palette.borderSecondary)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(SureSpacing.xl),
                  child: Row(
                    children: [
                      Expanded(
                        child: SureButton(
                          label: l.commonCancel,
                          onPressed:
                              _saving ? null : () => Navigator.pop(context),
                          variant: SureButtonVariant.outline,
                        ),
                      ),
                      const SizedBox(width: SureSpacing.lg),
                      Expanded(
                        flex: 2,
                        child: SureButton(
                          label: l.txDetailSaveCategory,
                          onPressed:
                              _selectedCategory == null ? null : _save,
                          loading: _saving,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final cents = _tx.amountCents ?? 0;
    final isIncome = _tx.nature == 'income';
    final trend = _tx.isInternalTransfer
        ? MoneyTrend.neutral
        : _tx.isRefund || isIncome
            ? MoneyTrend.inflow
            : MoneyTrend.outflow;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _tx.name,
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: SureSpacing.xs),
        MoneyText(
          MoneyMasker.mask(
            _tx.isRefund
                ? '退款 +${LocalMoneyFormat.plain(cents)}'
                : _tx.isInternalTransfer
                    ? LocalMoneyFormat.neutral(cents)
                    : LocalMoneyFormat.byNature(cents, _tx.nature),
            hidden: hidden,
          ),
          trend: trend,
          style: theme.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: SureSpacing.sm),
        _buildSourceBadge(context),
      ],
    );
  }

  Widget _buildSourceBadge(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_tx.hasAnyUserModification) {
      return LocalStatusBadge(
        label: l.txDetailStatusManualLocked,
        tone: LocalBadgeTone.warning,
      );
    }
    switch (_tx.classifySource) {
      case 'merchant_rule':
        return LocalStatusBadge(
          label: l.txDetailStatusMerchantRule,
          tone: LocalBadgeTone.info,
        );
      case 'keyword_rule':
        return LocalStatusBadge(
          label: l.txDetailStatusKeywordRule,
          tone: LocalBadgeTone.success,
        );
      default:
        return LocalStatusBadge(
          label: l.txDetailStatusUnclassified,
          tone: LocalBadgeTone.destructive,
        );
    }
  }

  Widget _buildDetails(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final empty = l.txDetailEmptyValue;
    String orEmpty(String? value) =>
        (value == null || value.isEmpty || value == '/') ? empty : value;

    final rows = <(String, String, String?)>[
      (
        l.txDetailCurrentCategory,
        orEmpty(_tx.categoryName),
        null,
      ),
      (
        l.txDetailTime,
        LocalMoneyFormat.fullDateTime(context, _tx.occurredAt),
        null,
      ),
      (l.txDetailProduct, orEmpty(_tx.productDesc), null),
      (l.txDetailPaymentMethod, orEmpty(_tx.paymentMethod), null),
      (l.txDetailType, orEmpty(_tx.rawType), null),
      (l.txDetailStatus, orEmpty(_tx.rawStatus), null),
      (l.txDetailExternalId, orEmpty(_tx.externalId), SureIcons.copy),
      (l.txDetailNotes, orEmpty(_tx.notes), null),
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: SureSpacing.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 88,
                  child: Text(
                    row.$1,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
                Expanded(
                  child: Text(
                    row.$2,
                    style: row.$3 == null
                        ? theme.textTheme.bodyMedium
                        : SureMoney.tabular(theme.textTheme.bodyMedium?.copyWith(
                            fontFamily: SureTokens.fontMono,
                            fontSize: 12,
                          )),
                  ),
                ),
                if (row.$3 != null)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: _tx.externalId ?? ''),
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l.txDetailIdCopied)),
                      );
                    },
                    icon: SureIcon(
                      row.$3!,
                      size: SureIconSize.sm,
                      color: palette.textSecondary,
                      semanticLabel: l.txDetailCopyId,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildAiSuggestionSection(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final suggestion = _aiSuggestion;

    if (suggestion == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_aiLoading || _aiError != null) ...[
            Text(
              _aiLoading ? l.aiDetailLoading : _aiError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: _aiError == null
                    ? palette.textSecondary
                    : palette.destructive,
              ),
            ),
            const SizedBox(height: SureSpacing.sm),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: SureButton(
              label: _aiError == null
                  ? l.aiDetailRequestButton
                  : l.commonTryAgain,
              size: SureButtonSize.sm,
              variant: SureButtonVariant.outline,
              loading: _aiLoading,
              leading: _aiError == null && !_aiLoading
                  ? const SureIcon(SureIcons.sparkles, size: SureIconSize.sm)
                  : null,
              onPressed: _aiLoading ? null : _requestAiSuggestion,
            ),
          ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.all(SureSpacing.md),
      decoration: BoxDecoration(
        color: palette.info.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(SureTokens.radiusLg),
        border: Border.all(color: palette.info.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wrap, not Row+Expanded: the badge is a pill and must keep its own
          // width (Expanded stretched its tint across the whole row), and the
          // confidence label has to be able to move to a second line at 2.0x
          // system text on a 360dp screen instead of squeezing the badge.
          Wrap(
            spacing: SureSpacing.sm,
            runSpacing: SureSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SureIcon(
                    SureIcons.sparkles,
                    size: SureIconSize.sm,
                    color: palette.info,
                  ),
                  const SizedBox(width: SureSpacing.xs),
                  LocalStatusBadge(
                    label: l.aiDetailPendingBadge,
                    tone: LocalBadgeTone.info,
                  ),
                ],
              ),
              Text(
                l.aiDetailConfidence((suggestion.confidence * 100).round()),
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.sm),
          Text(
            l.aiDetailRecommendedCategory(suggestion.suggestedCategoryName),
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: SureTokens.weightMedium),
          ),
          if (suggestion.reason.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.xs),
            Text(
              suggestion.reason,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ],
          const SizedBox(height: SureSpacing.md),
          // Wrap, never a bare Row: three labels cannot fit 296dp on a 360dp
          // screen and would overflow.
          Wrap(
            spacing: SureSpacing.md,
            runSpacing: SureSpacing.sm,
            children: [
              SureButton(
                label: l.aiDetailAdoptAndRemember,
                size: SureButtonSize.sm,
                onPressed: _saving || _normalizedMerchant == null
                    ? null
                    : () => _adoptAiSuggestion(remember: true),
              ),
              SureButton(
                label: l.aiDetailAdoptOnce,
                size: SureButtonSize.sm,
                variant: SureButtonVariant.outline,
                onPressed: _saving
                    ? null
                    : () => _adoptAiSuggestion(remember: false),
              ),
              SureButton(
                label: l.aiDetailDismiss,
                size: SureButtonSize.sm,
                variant: SureButtonVariant.ghost,
                onPressed: _saving
                    ? null
                    : () => setState(() => _aiSuggestion = null),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryPicker(BuildContext context) {
    final palette = SureColors.of(context).palette;
    // Expense categories first for expenses, income first for income; the
    // special ones (refund offset / internal transfer) always trail.
    final direction = _tx.nature == 'income' ? 'income' : 'expense';
    final ordered = [
      ..._categories.where((c) => c.direction == direction),
      ..._categories.where((c) => c.direction != direction),
    ];

    return Wrap(
      spacing: SureSpacing.md,
      runSpacing: SureSpacing.md,
      children: [
        for (final category in ordered)
          SureChip(
            key: ValueKey('txDetailCategory_${category.id}'),
            label: category.name,
            selected: category.id == _selectedCategoryId,
            leading: category.id == _selectedCategoryId
                ? SureIcon(
                    SureIcons.check,
                    size: SureIconSize.xs,
                    color: palette.textInverse,
                  )
                : null,
            onSelected: (_) =>
                setState(() => _selectedCategoryId = category.id),
          ),
      ],
    );
  }

  Widget _buildRememberCard(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final normalized = _normalizedMerchant;
    final category = _selectedCategory;
    final enabled = normalized != null && category != null;
    final selectedCategoryName = category?.name ?? '';

    return Container(
      padding: const EdgeInsets.all(SureSpacing.md),
      decoration: BoxDecoration(
        color: palette.containerInset,
        borderRadius: BorderRadius.circular(SureTokens.radiusLg),
      ),
      child: InkWell(
        onTap: enabled
            ? () => setState(() => _rememberMerchant = !_rememberMerchant)
            : null,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 32,
              height: 32,
              child: Checkbox(
                value: enabled && _rememberMerchant,
                onChanged: enabled
                    ? (value) =>
                        setState(() => _rememberMerchant = value ?? false)
                    : null,
              ),
            ),
            const SizedBox(width: SureSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.txDetailRememberMerchant,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: SureTokens.weightMedium),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    enabled
                        ? l.txDetailRememberMerchantHint(
                            normalized,
                            selectedCategoryName,
                          )
                        : l.txDetailRememberUnavailable,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
