import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/cash_flow.dart';
import '../models/wechat_bill_models.dart';
import '../providers/privacy_provider.dart';
import '../services/cn_bank_import_service.dart';
import '../services/log_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../widgets/local_status_badge.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_chip.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';

/// Preview filter tabs. `skipped` folds duplicates, zero-amount rows and
/// in-transit rows together (the batch table still stores the counts apart).
enum PreviewFilter { newRecords, skipped, refunds, errors }

/// Page 3 — the safety gate before anything is written to SQLite.
///
/// Pops `true` when a batch was committed so the import screen can refresh its
/// history list.
class WechatImportPreviewScreen extends StatefulWidget {
  const WechatImportPreviewScreen({
    super.key,
    required this.preview,
    required this.importService,
    this.bankImportService,
  });

  final WechatImportPreview preview;
  final WechatImportService importService;
  final CnBankImportService? bankImportService;

  @override
  State<WechatImportPreviewScreen> createState() =>
      _WechatImportPreviewScreenState();
}

class _WechatImportPreviewScreenState extends State<WechatImportPreviewScreen> {
  PreviewFilter _filter = PreviewFilter.newRecords;
  bool _committing = false;

  WechatImportPreview get _preview => widget.preview;

  List<WechatPreviewItem> _itemsFor(PreviewFilter filter) {
    switch (filter) {
      case PreviewFilter.newRecords:
        return _preview.newRecordItems;
      case PreviewFilter.skipped:
        return _preview.skippedOrIgnoredItems;
      case PreviewFilter.refunds:
        return _preview.newRefundItems;
      case PreviewFilter.errors:
        return _preview.errorItems;
    }
  }

  int _countFor(PreviewFilter filter) => _itemsFor(filter).length;

  Future<void> _commit() async {
    if (_committing || _preview.commitCount == 0) return;
    setState(() => _committing = true);
    final l = AppLocalizations.of(context);
    try {
      final result = _preview.source == 'bank'
          ? await (widget.bankImportService ?? CnBankImportService())
              .commitImportBatch(_preview)
          : await widget.importService.commitImportBatch(_preview);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.wechatImportCommitDone(result.insertedCount))),
      );
      Navigator.pop(context, true);
    } catch (e) {
      LogService.instance.warning(
        'WechatImport',
        'Commit failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.wechatImportCommitFailed),
          backgroundColor: SureColors.of(context).palette.destructive,
        ),
      );
      setState(() => _committing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final items = _itemsFor(_filter);

    return PopScope(
      canPop: !_committing,
      child: Scaffold(
        appBar: AppBar(title: Text(l.wechatImportPreviewTitle)),
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  SureSpacing.xl,
                  SureSpacing.md,
                  SureSpacing.xl,
                  SureSpacing.xl,
                ),
                children: [
                  _buildSummaryCard(context),
                  const SizedBox(height: SureSpacing.lg),
                  _buildFilters(context),
                  const SizedBox(height: SureSpacing.lg),
                  if (items.isEmpty)
                    _buildEmptyState(context, _filter)
                  else
                    SureListGroup(
                      children: [
                        for (final item in items) _buildRow(context, item),
                      ],
                    ),
                ],
              ),
            ),
            _buildBottomBar(context),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    String mask(String value) => MoneyMasker.mask(value, hidden: hidden);

    final start = DateTime.tryParse(_preview.periodStart ?? '');
    final end = DateTime.tryParse(_preview.periodEnd ?? '');
    final range = start != null && end != null
        ? LocalMoneyFormat.rangeLabel(context, CashFlowDateRange(start, end))
        : '';

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  range,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: palette.textSecondary),
                ),
              ),
              Text(
                _preview.currency,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: palette.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
          Text(
            _preview.fileName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          if (_preview.hasActiveDuplicateFileWarning) ...[
            const SizedBox(height: SureSpacing.md),
            _InlineNotice(
              icon: SureIcons.circleAlert,
              color: palette.warning,
              text: l.wechatImportPreviewDuplicateFileWarning(
                LocalMoneyFormat.shortDateTime(
                  context,
                  _preview.duplicateFileImportedAt,
                ),
              ),
            ),
          ],
          const SizedBox(height: SureSpacing.lg),
          Divider(height: 1, color: palette.borderSecondary),
          const SizedBox(height: SureSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: l.wechatImportPreviewNetExpense,
                  value: mask(LocalMoneyFormat.signed(
                    _preview.netExpenseCents,
                    expense: true,
                  )),
                  trend: _preview.netExpenseCents == 0
                      ? MoneyTrend.neutral
                      : MoneyTrend.outflow,
                ),
              ),
              const SizedBox(width: SureSpacing.lg),
              Expanded(
                child: _Stat(
                  label: l.wechatImportPreviewIncome,
                  value: mask(LocalMoneyFormat.signed(
                    _preview.totalIncomeCents,
                    expense: false,
                  )),
                  trend: _preview.totalIncomeCents == 0
                      ? MoneyTrend.neutral
                      : MoneyTrend.inflow,
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.lg),
          Divider(height: 1, color: palette.borderSecondary),
          const SizedBox(height: SureSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  label: l.wechatImportPreviewNetSavings,
                  value: mask(LocalMoneyFormat.signed(
                    _preview.netSavingsCents,
                    expense: _preview.netSavingsCents < 0,
                  )),
                  trend: _preview.netSavingsCents == 0
                      ? MoneyTrend.neutral
                      : _preview.netSavingsCents < 0
                          ? MoneyTrend.outflow
                          : MoneyTrend.inflow,
                ),
              ),
              const SizedBox(width: SureSpacing.lg),
              Expanded(
                child: Text(
                  l.wechatImportPreviewRefundCount(_preview.refundCount),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ),
            ],
          ),
          if (_preview.excessRefundCents > 0) ...[
            const SizedBox(height: SureSpacing.md),
            _InlineNotice(
              icon: SureIcons.circleCheck,
              color: palette.success,
              text: l.wechatImportPreviewRefundExcess(
                mask(LocalMoneyFormat.plain(_preview.excessRefundCents)),
              ),
            ),
          ],
          if (_preview.reconciledDuplicateCount > 0) ...[
            const SizedBox(height: SureSpacing.md),
            _InlineNotice(
              icon: SureIcons.circleCheck,
              color: palette.success,
              text:
                  '已自动识别 ${_preview.reconciledDuplicateCount} 笔微信绑卡跨源重复消费（总支出只计一次）',
            ),
          ],
          if (_preview.internalTransferCount > 0) ...[
            const SizedBox(height: SureSpacing.xs),
            Text(
              l.wechatImportPreviewTransferCount(_preview.internalTransferCount),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: palette.textSubdued),
            ),
          ],
          if (_preview.errorCount > 0) ...[
            const SizedBox(height: SureSpacing.md),
            InkWell(
              onTap: () =>
                  setState(() => _filter = PreviewFilter.errors),
              child: _InlineNotice(
                icon: SureIcons.circleAlert,
                color: palette.destructive,
                text: l.wechatImportPreviewErrorBanner(_preview.errorCount),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          SureChip(
            key: const ValueKey('previewFilter_newRecords'),
            label: l.wechatImportFilterNew(_countFor(PreviewFilter.newRecords)),
            selected: _filter == PreviewFilter.newRecords,
            onSelected: (_) =>
                setState(() => _filter = PreviewFilter.newRecords),
          ),
          const SizedBox(width: SureSpacing.md),
          SureChip(
            key: const ValueKey('previewFilter_skipped'),
            label: l.wechatImportFilterSkipped(_countFor(PreviewFilter.skipped)),
            selected: _filter == PreviewFilter.skipped,
            onSelected: (_) => setState(() => _filter = PreviewFilter.skipped),
          ),
          const SizedBox(width: SureSpacing.md),
          SureChip(
            key: const ValueKey('previewFilter_refunds'),
            label: l.wechatImportFilterRefund(_countFor(PreviewFilter.refunds)),
            selected: _filter == PreviewFilter.refunds,
            onSelected: (_) => setState(() => _filter = PreviewFilter.refunds),
          ),
          const SizedBox(width: SureSpacing.md),
          SureChip(
            key: const ValueKey('previewFilter_errors'),
            label: l.wechatImportFilterError(_countFor(PreviewFilter.errors)),
            selected: _filter == PreviewFilter.errors,
            onSelected: (_) => setState(() => _filter = PreviewFilter.errors),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, PreviewFilter filter) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final (icon, message, tone) = switch (filter) {
      PreviewFilter.newRecords => (
          SureIcons.circleCheck,
          l.wechatImportEmptyFilterNew,
          palette.success,
        ),
      PreviewFilter.skipped => (
          SureIcons.circleCheck,
          l.wechatImportEmptyFilterSkipped,
          palette.success,
        ),
      PreviewFilter.refunds => (
          SureIcons.refresh,
          l.wechatImportEmptyFilterRefund,
          palette.textSubdued,
        ),
      PreviewFilter.errors => (
          SureIcons.circleCheck,
          l.wechatImportEmptyFilterError,
          palette.success,
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SureSpacing.huge),
      child: Column(
        children: [
          SureIcon(icon, size: SureIconSize.xl, color: tone),
          const SizedBox(height: SureSpacing.lg),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: palette.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, WechatPreviewItem item) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final row = item.parsedRow;
    final isError = item.status == PreviewItemStatus.error;
    final isZero = item.status == PreviewItemStatus.skippedZero;
    final isDuplicate = item.status == PreviewItemStatus.skippedDuplicate;
    final isInTransit = item.status == PreviewItemStatus.skippedInTransit;
    final isRefund = item.status == PreviewItemStatus.newRefund;

    final title = row?.displayName ?? '';
    final subtitleParts = <String>[
      if (row != null)
        LocalMoneyFormat.shortDateTime(context, row.occurredAtIso),
      if (row?.paymentMethod != null && row!.paymentMethod!.isNotEmpty)
        row.paymentMethod!,
      if (item.categoryName != null) item.categoryName!,
    ];

    final amountText = row == null
        ? ''
        : isRefund
            ? '退款 +${LocalMoneyFormat.plain(row.amountCents)}'
            : item.isInternalTransfer
                ? LocalMoneyFormat.neutral(row.amountCents)
                : LocalMoneyFormat.byNature(row.amountCents, row.nature);

    final MoneyTrend trend;
    if (isRefund) {
      trend = MoneyTrend.inflow;
    } else if (isZero || isDuplicate || isInTransit) {
      trend = MoneyTrend.neutral;
    } else if (item.isInternalTransfer || row?.amountCents == 0) {
      // Excluded from income and spending, so it carries no direction colour.
      trend = MoneyTrend.neutral;
    } else {
      trend = row?.nature == 'income'
          ? MoneyTrend.inflow
          : MoneyTrend.outflow;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  isError
                      ? l.wechatImportRowErrorTitle(item.rowNumber)
                      : title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: SureTokens.weightMedium,
                    color: isZero || isDuplicate || isInTransit
                        ? palette.textSecondary
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: SureSpacing.md),
              if (row != null)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: MoneyText(
                      MoneyMasker.mask(amountText, hidden: hidden),
                      trend: trend,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
            ],
          ),
          if (subtitleParts.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitleParts.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          ],
          const SizedBox(height: SureSpacing.xs),
          Wrap(
            spacing: SureSpacing.xs,
            runSpacing: SureSpacing.xs,
            children: [
              if (item.classifySource == 'merchant_rule')
                LocalStatusBadge(
                  label: l.wechatImportStatusMerchantRule,
                  tone: LocalBadgeTone.info,
                ),
              if (isDuplicate)
                LocalStatusBadge(
                  label: l.wechatImportStatusSkipped,
                  tone: LocalBadgeTone.warning,
                ),
              if (isZero)
                LocalStatusBadge(
                  label: l.wechatImportStatusZero,
                  tone: LocalBadgeTone.neutral,
                ),
              if (isInTransit)
                LocalStatusBadge(
                  label: l.wechatImportStatusInTransit,
                  tone: LocalBadgeTone.neutral,
                ),
              if (isRefund)
                LocalStatusBadge(
                  label: l.wechatImportStatusRefund,
                  tone: LocalBadgeTone.success,
                ),
              if (isError)
                LocalStatusBadge(
                  label: l.wechatImportStatusError,
                  tone: LocalBadgeTone.destructive,
                ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
          Text(
            isError
                ? l.wechatImportRowRawSummary(item.rawSummary)
                : item.reason,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isError ? palette.destructive : palette.textSubdued,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final commitCount = _preview.commitCount;
    final canCommit = commitCount > 0 && !_committing;

    return Container(
      decoration: BoxDecoration(
        color: palette.container,
        border: Border(top: BorderSide(color: palette.borderSecondary)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            SureSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_preview.errorCount > 0 && commitCount == 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: SureSpacing.sm),
                  child: Text(
                    l.wechatImportAllErrors,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.destructive),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(bottom: SureSpacing.sm),
                  child: Text(
                    l.wechatImportCommitFooter(
                      commitCount,
                      _preview.refundCount,
                      _preview.skippedOrIgnoredCount,
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: SureButton(
                      label: l.commonCancel,
                      onPressed: _committing
                          ? null
                          : () => Navigator.pop(context, false),
                      variant: SureButtonVariant.outline,
                    ),
                  ),
                  const SizedBox(width: SureSpacing.lg),
                  Expanded(
                    flex: 2,
                    child: SureButton(
                      label: canCommit
                          ? l.wechatImportConfirmCommit(commitCount)
                          : l.wechatImportConfirmNothing,
                      onPressed: canCommit ? _commit : null,
                      loading: _committing,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.trend,
  });

  final String label;
  final String value;
  final MoneyTrend trend;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium
              ?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(
            value,
            trend: trend,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: SureTokens.weightMedium),
          ),
        ),
      ],
    );
  }
}

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.icon,
    required this.color,
    required this.text,
  });

  final String icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: SureIcon(icon, size: SureIconSize.sm, color: color),
        ),
        const SizedBox(width: SureSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: SureColors.of(context).palette.textSecondary,
                ),
          ),
        ),
      ],
    );
  }
}
