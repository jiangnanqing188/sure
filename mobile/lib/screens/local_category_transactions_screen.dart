import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/cash_flow.dart';
import '../models/offline_transaction.dart';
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
import 'local_transaction_detail_sheet.dart';

/// Category drill-down: every transaction behind one ranking row, newest first.
class LocalCategoryTransactionsScreen extends StatefulWidget {
  const LocalCategoryTransactionsScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    required this.side,
    required this.range,
    this.color,
    this.cashFlowService,
  });

  final String categoryId;
  final String categoryName;
  final CashFlowSide side;
  final CashFlowDateRange range;
  final String? color;
  final LocalCashFlowService? cashFlowService;

  @override
  State<LocalCategoryTransactionsScreen> createState() =>
      _LocalCategoryTransactionsScreenState();
}

class _LocalCategoryTransactionsScreenState
    extends State<LocalCategoryTransactionsScreen> {
  late final LocalCashFlowService _service;
  List<OfflineTransaction> _transactions = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _service = widget.cashFlowService ?? LocalCashFlowService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final rows = await _service.getTransactionsForCategory(
        range: widget.range,
        categoryId: widget.categoryId,
        side: widget.side,
      );
      if (!mounted) return;
      setState(() {
        _transactions = rows;
        _loading = false;
      });
    } catch (e) {
      LogService.instance.warning(
        'LocalCashFlow',
        'Failed to load category transactions with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _open(OfflineTransaction transaction) async {
    final changed = await showLocalTransactionDetailSheet(
      context,
      transaction: transaction,
    );
    if (changed == true) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;

    final totalCents = _transactions.fold<int>(
      0,
      (sum, tx) => sum + (tx.amountCents ?? 0),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l.localCashFlowDrillDownTitle(widget.categoryName))),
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
            SureCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          LocalMoneyFormat.rangeLabel(context, widget.range),
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: palette.textSecondary),
                        ),
                        const SizedBox(height: SureSpacing.xs),
                        MoneyText(
                          MoneyMasker.mask(
                            LocalMoneyFormat.signed(
                              totalCents,
                              expense: widget.side == CashFlowSide.expense,
                            ),
                            hidden: hidden,
                          ),
                          trend: widget.side == CashFlowSide.expense
                              ? MoneyTrend.outflow
                              : MoneyTrend.inflow,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontWeight: SureTokens.weightMedium),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    l.localCashFlowCategoryTransactions(_transactions.length),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(height: SureSpacing.xl),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: SureSpacing.huge),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_failed)
              SureCard(
                child: Column(
                  children: [
                    SureIcon(
                      SureIcons.circleAlert,
                      size: SureIconSize.xxl,
                      color: palette.destructive,
                    ),
                    const SizedBox(height: SureSpacing.lg),
                    Text(l.cashFlowTransactionsLoadFailed),
                    const SizedBox(height: SureSpacing.lg),
                    SureButton(
                      label: l.commonTryAgain,
                      onPressed: _load,
                    ),
                  ],
                ),
              )
            else if (_transactions.isEmpty)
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
                      l.localCashFlowDrillDownEmpty,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ],
                ),
              )
            else
              SureListGroup(
                children: [
                  for (final tx in _transactions)
                    _buildRow(context, tx, hidden: hidden),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    OfflineTransaction tx, {
    required bool hidden,
  }) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final cents = tx.amountCents ?? 0;
    final isIncome = tx.nature == 'income';
    final trend = tx.isInternalTransfer
        ? MoneyTrend.neutral
        : tx.isRefund || isIncome
            ? MoneyTrend.inflow
            : MoneyTrend.outflow;
    final subtitle = [
      LocalMoneyFormat.shortDateTime(context, tx.occurredAt),
      if (tx.paymentMethod != null && tx.paymentMethod!.isNotEmpty)
        tx.paymentMethod!,
    ].join(' · ');

    return SureListRow(
      key: ValueKey('localCategoryTx_${tx.localId}'),
      leading: _CategoryDot(
        color: CashFlowDonutChart.colorFromHex(
          widget.color,
          palette.textSubdued,
        ),
      ),
      title: tx.name,
      subtitle: subtitle,
      trailing: MoneyText(
        MoneyMasker.mask(
          tx.isRefund
              ? '退款 +${LocalMoneyFormat.plain(cents)}'
              : tx.isInternalTransfer
                  ? LocalMoneyFormat.neutral(cents)
                  : LocalMoneyFormat.byNature(cents, tx.nature),
          hidden: hidden,
        ),
        trend: trend,
        style: theme.textTheme.bodyMedium,
      ),
      onTap: () => _open(tx),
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
