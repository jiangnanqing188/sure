import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../models/offline_transaction.dart';
import '../providers/privacy_provider.dart';
import '../services/ai_assist_config_service.dart';
import '../services/ai_category_suggestion_service.dart';
import '../services/ai_payload_sanitizer.dart';
import '../services/log_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../widgets/ai_category_picker_sheet.dart';
import '../widgets/local_status_badge.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import 'ai_assist_settings_screen.dart';
import 'local_transaction_detail_sheet.dart';

/// Page — batch review of AI category suggestions for uncategorized merchants.
///
/// Hard rule from the spec: only rows with `user_modified_mask & maskCategory ==
/// 0` are ever listed or written, so an AI suggestion can never overwrite a
/// manual edit. With AI off the page still lists what needs classifying and
/// routes the user to settings instead of making any request.
class AiSuggestionReviewScreen extends StatefulWidget {
  const AiSuggestionReviewScreen({
    super.key,
    this.suggestionService,
    this.configService,
    this.importService,
  });

  final AiCategorySuggestionService? suggestionService;
  final AiAssistConfigService? configService;
  final WechatImportService? importService;

  /// Upper bound on rows loaded into this page; matches the "More" tab badge
  /// query so the two never disagree.
  static const int pageLimit = 500;

  @override
  State<AiSuggestionReviewScreen> createState() =>
      _AiSuggestionReviewScreenState();
}

class _AiSuggestionReviewScreenState extends State<AiSuggestionReviewScreen> {
  late final AiCategorySuggestionService _suggestions;
  late final AiAssistConfigService _configService;
  late final WechatImportService _importService;

  List<OfflineTransaction> _transactions = const [];
  List<LocalCategory> _categories = const [];
  final Map<String, AiCategorySuggestion> _byTxId = {};
  final Map<String, String> _errorsByTxId = {};
  final Set<String> _skipped = {};
  final Set<String> _busy = {};
  final Set<String> _expandedPreview = {};

  bool _loading = true;
  bool _aiEnabled = false;
  // Read from the config so a pre-request preview shows the same amount hint
  // the request would send.
  bool _sendExactAmount = false;
  bool _fetching = false;
  // Set by "cancel": the in-flight request finishes, then the batch loop stops
  // instead of continuing with the next slice.
  bool _fetchCancelled = false;
  int _fetchDone = 0;
  int _fetchTotal = 0;

  @override
  void initState() {
    super.initState();
    _suggestions = widget.suggestionService ?? AiCategorySuggestionService();
    _configService = widget.configService ?? AiAssistConfigService.instance;
    _importService = widget.importService ?? WechatImportService();
    unawaited(_load());
  }

  Future<void> _load() async {
    final config = await _configService.loadConfig();
    final categories = await _importService.getLocalCategories();
    List<OfflineTransaction> rows = const [];
    try {
      // Same cap as the "More" tab badge (local_main_navigation_screen), so the
      // entry count and the list the user lands on agree.
      rows = await _suggestions.loadUnclassifiedTransactions(
        limit: AiSuggestionReviewScreen.pageLimit,
      );
    } catch (e) {
      LogService.instance.warning(
        'AiSuggestionReview',
        'Loading unclassified rows failed with ${e.runtimeType}',
      );
    }
    if (!mounted) return;
    setState(() {
      _aiEnabled = config.enabled;
      _sendExactAmount = config.sendExactAmount;
      _categories = categories;
      _transactions = rows;
      _loading = false;
    });
  }

  List<OfflineTransaction> get _visible => _transactions
      .where((tx) => !_skipped.contains(tx.localId))
      .toList(growable: false);

  List<String> get _readyIds => _visible
      .map((tx) => tx.localId)
      .where(_byTxId.containsKey)
      .toList(growable: false);

  Future<void> _fetchSuggestions() async {
    if (_fetching || _visible.isEmpty) return;
    setState(() {
      _fetching = true;
      _fetchCancelled = false;
      _fetchDone = 0;
      _fetchTotal = _visible.length;
      _errorsByTxId.clear();
    });
    try {
      // Batches of 12 keep a single request small; the engine dedups identical
      // merchants across the whole batch so repeated shops cost one call.
      const batchSize = 12;
      final pending = _visible;
      for (var start = 0; start < pending.length; start += batchSize) {
        if (!mounted || _fetchCancelled) return;
        final slice = pending.skip(start).take(batchSize).toList(growable: false);
        final result = await _suggestions.suggestBatch(slice);
        if (!mounted) return;
        setState(() {
          for (final suggestion in result.suggestions) {
            _byTxId[suggestion.transactionId] = suggestion;
          }
          for (final entry in result.errorsByTransactionId.entries) {
            _errorsByTxId[entry.key] = entry.value.message;
          }
          _fetchDone += slice.length;
        });
      }
    } on AiAssistException catch (e) {
      if (!mounted) return;
      setState(() {
        for (final tx in _visible) {
          _errorsByTxId[tx.localId] = e.message;
        }
      });
    } catch (e) {
      LogService.instance.warning(
        'AiSuggestionReview',
        'Batch suggestion failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        for (final tx in _visible) {
          _errorsByTxId[tx.localId] = AppLocalizations.of(context)
              .aiReviewFetchFailed;
        }
      });
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  Future<void> _adopt(
    OfflineTransaction tx, {
    required String categoryId,
    required bool remember,
  }) async {
    if (_busy.contains(tx.localId)) return;
    setState(() => _busy.add(tx.localId));
    try {
      final updated = await _suggestions.acceptSuggestion(
        transactionId: tx.localId,
        categoryId: categoryId,
        rememberMerchant: remember,
      );
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      setState(() {
        _transactions = _transactions
            .where((t) => t.localId != updated.localId)
            .toList(growable: false);
        _byTxId.remove(tx.localId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            remember
                ? l.aiDetailAdoptedSnack(
                    updated.categoryName ?? '',
                    updated.merchantName ?? updated.name,
                  )
                : l.txDetailSaved(updated.categoryName ?? ''),
          ),
        ),
      );
    } catch (e) {
      LogService.instance.warning(
        'AiSuggestionReview',
        'Accepting suggestion failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).txDetailSaveFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(tx.localId));
    }
  }

  Future<void> _changeCategory(
    OfflineTransaction tx,
    AiCategorySuggestion? suggestion,
  ) async {
    final picked = await showAiCategoryPickerSheet(
      context,
      categories: _categories,
      direction: tx.nature,
      selectedId: suggestion?.suggestedCategoryId ?? tx.categoryId,
    );
    if (picked == null || !mounted) return;
    await _adopt(tx, categoryId: picked.id, remember: true);
  }

  Future<void> _adoptAll() async {
    final ready = _readyIds;
    if (ready.isEmpty) return;
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.aiReviewAdoptAllConfirmTitle),
        content: Text(l.aiReviewAdoptAllConfirmBody(ready.length)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.aiReviewAdoptAll(ready.length)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    var adopted = 0;
    for (final id in ready) {
      final suggestion = _byTxId[id];
      if (suggestion == null) continue;
      try {
        await _suggestions.acceptSuggestion(
          transactionId: id,
          categoryId: suggestion.suggestedCategoryId,
          rememberMerchant: true,
        );
        adopted++;
        if (!mounted) return;
        setState(() {
          _transactions = _transactions
              .where((t) => t.localId != id)
              .toList(growable: false);
          _byTxId.remove(id);
        });
      } catch (e) {
        LogService.instance.warning(
          'AiSuggestionReview',
          'Bulk accept failed with ${e.runtimeType}',
        );
      }
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppLocalizations.of(context).aiReviewAdoptAllDone(adopted),
        ),
      ),
    );
  }

  Future<void> _openDetail(OfflineTransaction tx) async {
    final saved = await showLocalTransactionDetailSheet(
      context,
      transaction: tx,
      importService: _importService,
    );
    if (saved == true && mounted) {
      setState(() {
        _transactions =
            _transactions.where((t) => t.localId != tx.localId).toList();
        _byTxId.remove(tx.localId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l.aiReviewTitle),
            if (!_loading && _visible.isNotEmpty)
              Text(
                l.aiMoreReviewCountBadge(_visible.length),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      SureSpacing.xl,
                      SureSpacing.md,
                      SureSpacing.xl,
                      // The commit footer draws its own SafeArea inset; with no
                      // footer the list is the last thing on screen.
                      _readyIds.isNotEmpty
                          ? SureSpacing.huge
                          : listBottomPadding(context),
                    ),
                    children: [
                      _buildSummaryCard(context),
                      if (_visible.isEmpty) ...[
                        const SizedBox(height: SureSpacing.xl),
                        _buildEmptyState(context),
                      ] else ...[
                        const SizedBox(height: SureSpacing.xl),
                        for (final tx in _visible) ...[
                          _buildSuggestionCard(context, tx),
                          const SizedBox(height: SureSpacing.lg),
                        ],
                      ],
                    ],
                  ),
                ),
                if (_readyIds.isNotEmpty) _buildFooter(context),
              ],
            ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final count = _visible.length;

    return SureCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SureIcon(
                SureIcons.sparkles,
                size: SureIconSize.md,
                color: palette.info,
              ),
              const SizedBox(width: SureSpacing.sm),
              Expanded(
                child: Text(
                  _aiEnabled
                      ? l.aiReviewSummaryHeader(count)
                      : l.aiMoreReviewSubtitle,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: SureTokens.weightSemibold),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
          Text(
            _aiEnabled
                ? l.aiReviewPrivacyHint
                : l.aiSettingsMasterToggleSubtitle,
            style:
                theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.lg),
          if (_fetching) ...[
            LinearProgressIndicator(
              value: _fetchTotal == 0 ? null : _fetchDone / _fetchTotal,
              minHeight: 4,
            ),
            const SizedBox(height: SureSpacing.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.aiReviewFetchingProgress(_fetchDone, _fetchTotal),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _fetchCancelled = true),
                  child: Text(l.commonCancel),
                ),
              ],
            ),
          ] else
            SureButton(
              label: _aiEnabled
                  ? l.aiReviewFetchAllButton
                  : l.aiGateDialogGoSettings,
              onPressed: count == 0
                  ? null
                  : () async {
                      if (_aiEnabled) {
                        await _fetchSuggestions();
                      } else {
                        await _openSettings();
                      }
                    },
              fullWidth: true,
              leading: SureIcon(
                _aiEnabled ? SureIcons.sparkles : SureIcons.keyRound,
                size: SureIconSize.md,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AiAssistSettingsScreen()),
    );
    if (!mounted) return;
    final config = await _configService.loadConfig();
    if (!mounted) return;
    setState(() => _aiEnabled = config.enabled);
  }

  Widget _buildEmptyState(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      child: Column(
        children: [
          SureIcon(
            SureIcons.circleCheck,
            size: SureIconSize.xl,
            color: palette.success,
          ),
          const SizedBox(height: SureSpacing.md),
          Text(
            l.aiReviewEmptyTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(fontWeight: SureTokens.weightMedium),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureButton(
            label: l.localLedgerTitle,
            variant: SureButtonVariant.outline,
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestionCard(BuildContext context, OfflineTransaction tx) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final suggestion = _byTxId[tx.localId];
    final error = _errorsByTxId[tx.localId];
    final busy = _busy.contains(tx.localId);
    final cents = tx.amountCents ?? 0;
    final trend = tx.nature == 'income' ? MoneyTrend.inflow : MoneyTrend.outflow;
    final merchant = tx.merchantName?.trim().isNotEmpty == true
        ? tx.merchantName!.trim()
        : tx.name;

    return SureCard(
      padding: const EdgeInsets.all(SureSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  merchant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: SureTokens.weightMedium),
                ),
              ),
              const SizedBox(width: SureSpacing.md),
              MoneyText(
                MoneyMasker.mask(
                  LocalMoneyFormat.byNature(cents, tx.nature),
                  hidden: hidden,
                ),
                trend: trend,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 2),
          InkWell(
            onTap: () {
              setState(() {
                if (_expandedPreview.contains(tx.localId)) {
                  _expandedPreview.remove(tx.localId);
                } else {
                  _expandedPreview.add(tx.localId);
                }
              });
            },
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${LocalMoneyFormat.shortDateTime(context, tx.occurredAt)} · '
                    '${l.aiReviewRedactedKey(suggestion?.sanitizedInput.merchant ?? merchant)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSubdued),
                  ),
                ),
                SureIcon(
                  _expandedPreview.contains(tx.localId)
                      ? SureIcons.chevronUp
                      : SureIcons.chevronDown,
                  size: SureIconSize.sm,
                  color: palette.textSubdued,
                ),
              ],
            ),
          ),
          // Expandable before the request too: the user can inspect exactly what
          // would be sent (built locally by the same sanitizer the request
          // uses), instead of a chevron that flips and reveals nothing.
          if (_expandedPreview.contains(tx.localId)) ...[
            const SizedBox(height: SureSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(SureSpacing.sm),
              decoration: BoxDecoration(
                color: palette.containerInset,
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Text(
                _previewTextFor(tx, suggestion),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: SureTokens.fontMono,
                  fontSize: 12,
                  color: palette.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
          ],
          const SizedBox(height: SureSpacing.md),
          Wrap(
            spacing: SureSpacing.md,
            runSpacing: SureSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LocalStatusBadge(
                label: tx.categoryName?.trim().isNotEmpty == true
                    ? tx.categoryName!.trim()
                    : l.txDetailStatusUnclassified,
                tone: LocalBadgeTone.warning,
              ),
              SureIcon(
                SureIcons.chevronRight,
                size: SureIconSize.xs,
                color: palette.textSubdued,
              ),
              if (suggestion != null) ...[
                LocalStatusBadge(
                  label:
                      '${suggestion.suggestedCategoryName} · ${(suggestion.confidence * 100).round()}%',
                  tone: LocalBadgeTone.info,
                ),
              ] else
                Text(
                  error ?? l.aiReviewNoSuggestionYet,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: error != null ? palette.destructive : palette.textSubdued,
                  ),
                ),
            ],
          ),
          if (suggestion != null && suggestion.reason.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.sm),
            Text(
              suggestion.reason,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ],
          if (suggestion != null) ...[
            const SizedBox(height: SureSpacing.md),
            Wrap(
              spacing: SureSpacing.md,
              runSpacing: SureSpacing.sm,
              children: [
                SureButton(
                  label: l.aiDetailAdoptAndRemember,
                  size: SureButtonSize.sm,
                  loading: busy,
                  onPressed: busy
                      ? null
                      : () => _adopt(
                            tx,
                            categoryId: suggestion.suggestedCategoryId,
                            remember: true,
                          ),
                ),
                SureButton(
                  label: l.aiReviewChangeCategory,
                  size: SureButtonSize.sm,
                  variant: SureButtonVariant.outline,
                  onPressed: busy ? null : () => _changeCategory(tx, suggestion),
                ),
                SureButton(
                  label: l.aiReviewSkip,
                  size: SureButtonSize.sm,
                  variant: SureButtonVariant.ghost,
                  onPressed: busy
                      ? null
                      : () => setState(() => _skipped.add(tx.localId)),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: SureSpacing.md),
            Wrap(
              spacing: SureSpacing.md,
              runSpacing: SureSpacing.sm,
              children: [
                SureButton(
                  label: l.txDetailModifyCategory,
                  size: SureButtonSize.sm,
                  variant: SureButtonVariant.outline,
                  onPressed: () => _openDetail(tx),
                ),
                SureButton(
                  label: l.aiReviewSkip,
                  size: SureButtonSize.sm,
                  variant: SureButtonVariant.ghost,
                  onPressed: () => setState(() => _skipped.add(tx.localId)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Payload to show for a row: the one already sent, or — before any request
  /// — the same sanitizer run locally over the stored transaction.
  String _previewTextFor(
    OfflineTransaction tx,
    AiCategorySuggestion? suggestion,
  ) {
    final payload = suggestion?.sanitizedInput ??
        AiPayloadSanitizer.sanitizeOfflineTransaction(
          tx,
          availableCategories: _categories,
          sendExactAmount: _sendExactAmount,
        );
    return _previewText(payload.toJson());
  }

  String _previewText(Map<String, dynamic> payload) {
    final l = AppLocalizations.of(context);
    final lines = <String>[];
    for (final entry in payload.entries) {
      if (entry.key == 'categories') {
        final list = entry.value;
        lines.add(
          '  "categories": ['
          '${l.aiPreviewCategoriesCount(list is List ? list.length : 0)}]',
        );
        continue;
      }
      final value = entry.value;
      final rendered =
          value is num || value is bool ? '$value' : '"${value ?? ''}"';
      lines.add('  "${entry.key}": $rendered');
    }
    // Join with commas rather than trailing each line: a trailing comma made
    // the preview invalid JSON.
    return '{\n${lines.join(',\n')}\n}';
  }

  Widget _buildFooter(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final count = _readyIds.length;
    return Container(
      decoration: BoxDecoration(
        color: palette.container,
        border: Border(top: BorderSide(color: palette.borderSecondary)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(SureSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.aiReviewReadyHint(count),
                style:
                    theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: SureSpacing.md),
              SureButton(
                label: l.aiReviewAdoptAll(count),
                fullWidth: true,
                onPressed: _fetching ? null : _adoptAll,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
