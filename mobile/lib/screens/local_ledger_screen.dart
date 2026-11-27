import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/offline_transaction.dart';
import '../providers/privacy_provider.dart';
import '../services/local_cash_flow_service.dart';
import '../services/log_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_text_field.dart';
import 'local_transaction_detail_sheet.dart';

/// Local ledger list with keyword search, used by the "More" tab.
class LocalLedgerScreen extends StatefulWidget {
  const LocalLedgerScreen({super.key, this.cashFlowService, this.pageSize = 50});

  final LocalCashFlowService? cashFlowService;
  final int pageSize;

  @override
  State<LocalLedgerScreen> createState() => _LocalLedgerScreenState();
}

class _LocalLedgerScreenState extends State<LocalLedgerScreen> {
  late final LocalCashFlowService _service;
  final _searchController = TextEditingController();
  List<OfflineTransaction> _transactions = const [];
  bool _loading = true;
  bool _failed = false;
  int _limit = 50;

  @override
  void initState() {
    super.initState();
    _service = widget.cashFlowService ?? LocalCashFlowService();
    _limit = widget.pageSize;
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final rows = await _service.queryLocalTransactions(
        searchQuery: _searchController.text,
        limit: _limit,
      );
      if (!mounted) return;
      setState(() {
        _transactions = rows;
        _loading = false;
      });
    } catch (e) {
      LogService.instance.warning(
        'LocalLedger',
        'Failed to load transactions with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _loadMore() {
    _limit += widget.pageSize;
    _load();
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

    return Scaffold(
      appBar: AppBar(title: Text(l.localLedgerTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              SureSpacing.xl,
              SureSpacing.md,
              SureSpacing.xl,
              SureSpacing.sm,
            ),
            child: SureTextField(
              controller: _searchController,
              hint: l.localLedgerSearchHint,
              prefixIcon: const Icon(Icons.search),
              textInputAction: TextInputAction.search,
              onFieldSubmitted: (_) => _load(),
            ),
          ),
          Expanded(
            child: RefreshIndicator(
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
                  if (_loading)
                    const Padding(
                      padding:
                          EdgeInsets.symmetric(vertical: SureSpacing.huge),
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
                          Text(l.localLedgerLoadFailed),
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
                            l.localLedgerEmpty,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    )
                  else ...[
                    SureListGroup(
                      children: [
                        for (final tx in _transactions) _buildRow(context, tx),
                      ],
                    ),
                    if (_transactions.length >= _limit) ...[
                      const SizedBox(height: SureSpacing.lg),
                      SureButton(
                        label: l.localLedgerLoadMore,
                        onPressed: _loadMore,
                        variant: SureButtonVariant.outline,
                        fullWidth: true,
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(BuildContext context, OfflineTransaction tx) {
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final cents = tx.amountCents ?? 0;
    final isIncome = tx.nature == 'income';
    final trend = tx.isInternalTransfer
        ? MoneyTrend.neutral
        : tx.isRefund || isIncome
            ? MoneyTrend.inflow
            : MoneyTrend.outflow;
    final subtitle = [
      LocalMoneyFormat.shortDateTime(context, tx.occurredAt),
      if (tx.categoryName != null) tx.categoryName!,
    ].join(' · ');

    return SureListRow(
      key: ValueKey('localLedgerRow_${tx.localId}'),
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
