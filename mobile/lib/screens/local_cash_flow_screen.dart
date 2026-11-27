import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/cash_flow.dart';
import '../providers/privacy_provider.dart';
import '../services/local_cash_flow_service.dart';
import '../services/log_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../widgets/cash_flow_donut_chart.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_segmented_control.dart';
import 'local_category_transactions_screen.dart';
import 'wechat_import_screen.dart';

/// Page 4 — monthly income/spending with category ranking, all computed from
/// the local SQLite ledger by [LocalCashFlowService].
class LocalCashFlowScreen extends StatefulWidget {
  const LocalCashFlowScreen({
    super.key,
    this.cashFlowService,
    this.onImportRequested,
    this.initialMonth,
    this.showAppBar = true,
  });

  final LocalCashFlowService? cashFlowService;

  /// Invoked by the "Import WeChat bill" shortcut. Defaults to pushing the
  /// import screen.
  final VoidCallback? onImportRequested;

  final DateTime? initialMonth;

  /// False when hosted by the local shell, which already draws the top bar.
  final bool showAppBar;

  @override
  State<LocalCashFlowScreen> createState() => LocalCashFlowScreenState();
}

class LocalCashFlowScreenState extends State<LocalCashFlowScreen> {
  late final LocalCashFlowService _service;
  late DateTime _month;
  CashFlowSide _side = CashFlowSide.expense;
  LocalCashFlowSummary? _summary;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _service = widget.cashFlowService ?? LocalCashFlowService();
    final now = DateTime.now();
    final initial = widget.initialMonth ?? now;
    _month = DateTime(initial.year, initial.month, 1);
    _load();
  }

  /// Public so the shell can refresh the tab after an import completes.
  Future<void> reload() => _load();

  CashFlowDateRange get _range => monthRange(_month);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final summary = await _service.getCashFlowSummary(range: _range);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _loading = false;
      });
    } catch (e) {
      LogService.instance.warning(
        'LocalCashFlow',
        'Failed to load summary with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _shiftMonth(int delta) {
    final next = DateTime(_month.year, _month.month + delta, 1);
    final now = DateTime.now();
    final current = DateTime(now.year, now.month, 1);
    if (next.isAfter(current)) return;
    setState(() => _month = next);
    _load();
  }

  void _openImport() {
    if (widget.onImportRequested != null) {
      widget.onImportRequested!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const WechatImportScreen()),
    ).then((_) => _load());
  }

  /// Cents drawn in the ring: the sum of the positive category buckets.
  static int _plottedCents(List<CashFlowCategory> categories) =>
      categories.fold<int>(
        0,
        (sum, category) => sum + (category.amount * 100).round(),
      );

  void _openCategory(CashFlowCategory category) {
    final categoryId = category.categoryId;
    if (categoryId == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocalCategoryTransactionsScreen(
          categoryId: categoryId,
          categoryName: category.name,
          side: _side,
          range: _range,
          color: category.color,
          cashFlowService: _service,
        ),
      ),
    ).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);

    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(
              automaticallyImplyLeading: false,
              title: Text(l.localCashFlowTitle),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            listBottomPadding(context),
          ),
          children: [
            _buildMonthStepper(context),
            const SizedBox(height: SureSpacing.xl),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: SureSpacing.huge * 2),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_failed)
              _buildError(context)
            else if (_summary != null)
              ..._buildReport(context, _summary!),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthStepper(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final now = DateTime.now();
    final atCurrentMonth =
        _month.year == now.year && _month.month == now.month;

    return Row(
      children: [
        IconButton(
          key: const ValueKey('localCashFlowPrevMonth'),
          onPressed: () => _shiftMonth(-1),
          icon: Transform.rotate(
            angle: 3.14159,
            child: SureIcon(
              SureIcons.chevronRight,
              size: SureIconSize.md,
              color: palette.textSecondary,
            ),
          ),
          tooltip: AppLocalizations.of(context).budgetsPreviousMonth,
        ),
        Expanded(
          child: Text(
            LocalMoneyFormat.monthLabel(context, _month),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          key: const ValueKey('localCashFlowNextMonth'),
          onPressed: atCurrentMonth ? null : () => _shiftMonth(1),
          icon: SureIcon(
            SureIcons.chevronRight,
            size: SureIconSize.md,
            color: atCurrentMonth
                ? palette.textSubdued
                : palette.textSecondary,
          ),
          tooltip: AppLocalizations.of(context).budgetsNextMonth,
        ),
      ],
    );
  }

  Widget _buildError(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    return SureCard(
      child: Column(
        children: [
          SureIcon(
            SureIcons.circleAlert,
            size: SureIconSize.xxl,
            color: palette.destructive,
          ),
          const SizedBox(height: SureSpacing.lg),
          Text(
            l.localCashFlowLoadFailed,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: SureSpacing.lg),
          SureButton(
            label: l.commonTryAgain,
            onPressed: _load,
            leading: const SureIcon(SureIcons.refresh, size: SureIconSize.sm),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildReport(
    BuildContext context,
    LocalCashFlowSummary summary,
  ) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final report = summary.report;
    final categories = report.categoriesFor(_side);

    return [
      _buildSummaryCard(context, summary),
      const SizedBox(height: SureSpacing.xl),
      if (report.isEmpty)
        SureCard(
          child: Column(
            children: [
              SureIcon(
                SureIcons.receipt,
                size: SureIconSize.xxl,
                color: palette.textSubdued,
              ),
              const SizedBox(height: SureSpacing.lg),
              Text(
                l.localCashFlowEmptyTitle(
                  LocalMoneyFormat.monthLabel(context, _month),
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: SureSpacing.sm),
              Text(
                l.localCashFlowEmptySubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: SureSpacing.xl),
              SureButton(
                label: l.wechatImportTitle,
                onPressed: _openImport,
                leading: const SureIcon(
                  SureIcons.upload,
                  size: SureIconSize.sm,
                ),
              ),
            ],
          ),
        )
      else ...[
        SureSegmentedControl<CashFlowSide>(
          selected: _side,
          onChanged: (side) => setState(() => _side = side),
          segments: [
            SureSegment(
              value: CashFlowSide.expense,
              label: l.cashFlowExpenses,
            ),
            SureSegment(value: CashFlowSide.income, label: l.cashFlowIncome),
          ],
        ),
        const SizedBox(height: SureSpacing.xl),
        if (categories.isEmpty)
          SureCard(
            child: Text(
              _side == CashFlowSide.expense
                  ? l.localCashFlowNoNetExpense
                  : l.cashFlowNoIncome,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: palette.textSecondary),
            ),
          )
        else ...[
          _buildDonutCard(
            context,
            summary,
            categories,
            // Refunds that reduced the period total without reducing any
            // category bucket (no matching purchase on record). Comparing
            // against the plotted sum, not the net total, is what isolates them.
            unattributedRefundCents: summary.hasRefundOffset
                ? summary.refundOffsetCents -
                    (summary.grossExpenseCents - _plottedCents(categories))
                : 0,
          ),
          const SizedBox(height: SureSpacing.xl),
          SureListGroup(
            header: _side == CashFlowSide.expense
                ? l.cashFlowExpensesByCategory
                : l.cashFlowIncomeByCategory,
            children: [
              for (final category in categories)
                _buildCategoryRow(context, summary, category),
            ],
          ),
        ],
      ],
    ];
  }

  Widget _buildSummaryCard(
    BuildContext context,
    LocalCashFlowSummary summary,
  ) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    String mask(String v) => MoneyMasker.mask(v, hidden: hidden);
    final report = summary.report;

    return SureCard(
      key: const ValueKey('localCashFlowSummary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  LocalMoneyFormat.rangeLabel(context, _range),
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: palette.textSecondary),
                ),
              ),
              SureButton(
                label: l.wechatImportTitle,
                onPressed: _openImport,
                variant: SureButtonVariant.ghost,
                size: SureButtonSize.sm,
                leading: const SureIcon(
                  SureIcons.upload,
                  size: SureIconSize.sm,
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.lg),
          Text(
            l.localCashFlowNetBalance,
            style: theme.textTheme.labelMedium
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.xs),
          MoneyText(
            mask(LocalMoneyFormat.signed(
              summary.netSavingsCents,
              expense: summary.netSavingsCents < 0,
            )),
            trend: summary.netSavingsCents == 0
                ? MoneyTrend.neutral
                : summary.netSavingsCents < 0
                    ? MoneyTrend.outflow
                    : MoneyTrend.inflow,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: SureTokens.weightMedium),
          ),
          if (report.savingsRate != null) ...[
            const SizedBox(height: 2),
            Text(
              l.cashFlowSavingsRate(
                mask(LocalMoneyFormat.percent(context, report.savingsRate!)),
              ),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          ],
          const SizedBox(height: SureSpacing.lg),
          Divider(height: 1, color: palette.borderSecondary),
          const SizedBox(height: SureSpacing.lg),
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  label: l.localCashFlowTotalIncome,
                  value: mask(LocalMoneyFormat.signed(
                    summary.realIncomeCents,
                    expense: false,
                  )),
                  trend: summary.realIncomeCents == 0
                      ? MoneyTrend.neutral
                      : MoneyTrend.inflow,
                ),
              ),
              const SizedBox(width: SureSpacing.lg),
              Expanded(
                child: _SummaryStat(
                  label: l.localCashFlowTotalExpenses,
                  value: mask(LocalMoneyFormat.signed(
                    summary.netExpenseCents,
                    expense: true,
                  )),
                  trend: summary.netExpenseCents == 0
                      ? MoneyTrend.neutral
                      : MoneyTrend.outflow,
                ),
              ),
            ],
          ),
          if (summary.hasRefundOffset || summary.internalTransferCount > 0) ...[
            const SizedBox(height: SureSpacing.lg),
            _NoticeBar(
              text: l.localCashFlowRefundOffsetNotice(
                mask(LocalMoneyFormat.plain(summary.refundOffsetCents)),
                summary.internalTransferCount,
              ),
            ),
          ],
          if (summary.hasExcessRefund) ...[
            const SizedBox(height: SureSpacing.sm),
            _NoticeBar(
              icon: SureIcons.circleCheck,
              color: palette.success,
              text: l.localCashFlowRefundExcessNotice(
                mask(LocalMoneyFormat.plain(summary.excessRefundCents)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDonutCard(
    BuildContext context,
    LocalCashFlowSummary summary,
    List<CashFlowCategory> categories, {
    required int unattributedRefundCents,
  }) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final isIncome = _side == CashFlowSide.income;
    // The centre must equal what the slices add up to. Refunds that matched no
    // purchase reduce the net total without belonging to any category, so the
    // net figure from the report would disagree with the ring (and with the
    // percentages, which are already relative to this same sum).
    final plottedCents = _plottedCents(categories);

    return SureCard(
      child: Column(
        children: [
          Center(
            child: CashFlowDonutChart(
          key: const ValueKey('localCashFlowDonut'),
          semanticLabel: isIncome
              ? AppLocalizations.of(context).cashFlowIncomeByCategory
              : AppLocalizations.of(context).cashFlowExpensesByCategory,
          hidden: hidden,
          size: 192,
          segments: [
            for (final category in categories)
              DonutSegment(
                value: category.amount,
                color: CashFlowDonutChart.colorFromHex(
                  category.color,
                  palette.textSubdued,
                ),
              ),
          ],
          center: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isIncome
                    ? AppLocalizations.of(context).cashFlowIncome
                    : AppLocalizations.of(context).localCashFlowCategoryTotal,
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: palette.textSecondary),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  MoneyMasker.mask(
                    LocalMoneyFormat.plain(plottedCents),
                    hidden: hidden,
                  ),
                  style: SureMoney.tabular(
                    theme.textTheme.titleLarge?.copyWith(
                      fontWeight: SureTokens.weightMedium,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
            ),
          ),
          if (!isIncome && unattributedRefundCents > 0) ...[
            const SizedBox(height: SureSpacing.lg),
            _NoticeBar(
              text:
                  AppLocalizations.of(context).localCashFlowUnattributedRefund(
                MoneyMasker.mask(
                  LocalMoneyFormat.plain(unattributedRefundCents),
                  hidden: hidden,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryRow(
    BuildContext context,
    LocalCashFlowSummary summary,
    CashFlowCategory category,
  ) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final categoryId = category.categoryId;
    final count = categoryId == null
        ? 0
        : (summary.expenseCategoryCounts[categoryId] ??
            summary.incomeCategoryCounts[categoryId] ??
            0);
    final color = CashFlowDonutChart.colorFromHex(
      category.color,
      palette.textSubdued,
    );
    final isIncome = _side == CashFlowSide.income;

    return SureListRow(
      key: ValueKey('localCashFlowCategory_${category.id}'),
      leading: _CategoryDot(color: color),
      title: category.name,
      subtitle: isIncome
          ? AppLocalizations.of(context).cashFlowShareOfIncome(
              MoneyMasker.mask(
                LocalMoneyFormat.percent(context, category.percentage),
                hidden: hidden,
              ),
            )
          : AppLocalizations.of(context).cashFlowShareOfExpenses(
              MoneyMasker.mask(
                LocalMoneyFormat.percent(context, category.percentage),
                hidden: hidden,
              ),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                MoneyMasker.mask(
                  LocalMoneyFormat.plain((category.amount * 100).round()),
                  hidden: hidden,
                ),
                style: SureMoney.tabular(
                  theme.textTheme.titleSmall?.copyWith(
                    fontWeight: SureTokens.weightMedium,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (count > 0)
                Text(
                  AppLocalizations.of(context)
                      .localCashFlowCategoryTransactions(count),
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: palette.textSubdued),
                ),
            ],
          ),
          const SizedBox(width: SureSpacing.sm),
          SureIcon(
            SureIcons.chevronRight,
            size: SureIconSize.md,
            color: palette.textSubdued,
          ),
        ],
      ),
      onTap: categoryId == null ? null : () => _openCategory(category),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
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

class _NoticeBar extends StatelessWidget {
  const _NoticeBar({
    required this.text,
    this.icon = SureIcons.circleCheck,
    this.color,
  });

  final String text;
  final String icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = SureColors.of(context).palette;
    return Container(
      padding: const EdgeInsets.all(SureSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceInset,
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: SureIcon(
              icon,
              size: SureIconSize.sm,
              color: color ?? palette.textSecondary,
            ),
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: palette.textSecondary,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryDot extends StatelessWidget {
  const _CategoryDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}
