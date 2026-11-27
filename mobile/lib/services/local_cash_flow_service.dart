import 'dart:math' as math;

import '../models/cash_flow.dart';
import '../models/local_category.dart';
import '../models/offline_transaction.dart';
import '../utils/wechat_amount_utils.dart';
import 'database_helper.dart';

class LocalCashFlowSummary {
  final CashFlowReport report;
  final int realIncomeCents;
  final int grossExpenseCents;
  final int refundOffsetCents;
  final int netExpenseCents;
  final int excessRefundCents;
  final int netSavingsCents;
  final int internalTransferCount;
  final Map<String, int> expenseCategoryCents;
  final Map<String, int> expenseCategoryCounts;
  final Map<String, int> incomeCategoryCents;
  final Map<String, int> incomeCategoryCounts;

  const LocalCashFlowSummary({
    required this.report,
    required this.realIncomeCents,
    required this.grossExpenseCents,
    required this.refundOffsetCents,
    required this.netExpenseCents,
    required this.excessRefundCents,
    required this.netSavingsCents,
    required this.internalTransferCount,
    required this.expenseCategoryCents,
    required this.expenseCategoryCounts,
    required this.incomeCategoryCents,
    required this.incomeCategoryCounts,
  });

  bool get hasExcessRefund => excessRefundCents > 0;
  bool get hasRefundOffset => refundOffsetCents > 0;
}

class _CategoryBucket {
  int netCents = 0;
  int count = 0;
}

/// Offline SQLite cash-flow & category ranking aggregator.
///
/// Enforces:
/// - Integer-cent arithmetic (`amount_cents >= 0`),
/// - Refunds offset expenses rather than inflating income,
/// - `net_expense_cents = max(0, gross_expense_cents - refund_offset_cents)`,
/// - Conservation `net_savings_cents = real_income + refund_offset - gross_expense`,
/// - Category ranking keeps only positive net categories (`raw_cat_net > 0`)
///   and guards against division by zero (`NaN`/`Infinity`).
class LocalCashFlowService {
  LocalCashFlowService({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  Future<LocalCashFlowSummary> getCashFlowSummary({
    required CashFlowDateRange range,
    String? accountId,
    String currency = 'CNY',
  }) async {
    final db = await _dbHelper.database;

    final catRows = await db.query('local_categories');
    final categoryById = <String, LocalCategory>{
      for (final row in catRows)
        row['id'] as String: LocalCategory.fromDatabaseMap(row),
    };

    final whereParts = <String>[
      'date >= ?',
      'date <= ?',
      'COALESCE(excluded, 0) = 0',
      "(kind IS NULL OR kind NOT IN ('funds_movement', 'cc_payment', 'one_time'))",
      '(split_parent IS NULL OR split_parent = 0)',
    ];
    final whereArgs = <Object?>[range.startIso, range.endIso];
    if (accountId != null && accountId.isNotEmpty) {
      whereParts.add('account_id = ?');
      whereArgs.add(accountId);
    }

    final rows = await db.query(
      'transactions',
      columns: [
        'nature',
        'amount_cents',
        'amount_decimal',
        'amount',
        'category_id',
        'category_name',
        'is_refund',
      ],
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
    );

    final transferCountWhere = <String>[
      'date >= ?',
      'date <= ?',
      'is_internal_transfer = 1',
    ];
    final transferCountArgs = <Object?>[range.startIso, range.endIso];
    if (accountId != null && accountId.isNotEmpty) {
      transferCountWhere.add('account_id = ?');
      transferCountArgs.add(accountId);
    }
    final transferRows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions '
      'WHERE ${transferCountWhere.join(' AND ')}',
      transferCountArgs,
    );
    final internalTransferCount =
        (transferRows.first['cnt'] as num?)?.toInt() ?? 0;

    var realIncomeCents = 0;
    var grossExpenseCents = 0;
    var refundOffsetCents = 0;

    final expenseBuckets = <String, _CategoryBucket>{};
    final incomeBuckets = <String, _CategoryBucket>{};
    final fallbackNames = <String, String>{};

    for (final row in rows) {
      final cents = (row['amount_cents'] as num?)?.toInt() ??
          WechatAmountUtils.parseLegacyBackfillCents(
            (row['amount_decimal'] as String?) ?? (row['amount'] as String?),
          ) ??
          0;
      if (cents <= 0) continue;

      final isRefund = ((row['is_refund'] as num?)?.toInt() ?? 0) != 0;
      final nature = row['nature'] as String;
      final rawCatId = row['category_id'] as String?;
      final rawCatName = row['category_name'] as String?;

      if (isRefund) {
        refundOffsetCents += cents;
        if (rawCatId != null &&
            rawCatId.isNotEmpty &&
            rawCatId != LocalCategory.refundOffsetCategoryId &&
            rawCatId != LocalCategory.internalTransferCategoryId) {
          final bucket =
              expenseBuckets.putIfAbsent(rawCatId, _CategoryBucket.new);
          bucket.netCents -= cents;
          bucket.count += 1;
          if (rawCatName != null && rawCatName.isNotEmpty) {
            fallbackNames.putIfAbsent(rawCatId, () => rawCatName);
          }
        }
        continue;
      }

      if (nature == 'expense') {
        grossExpenseCents += cents;
        final catId = (rawCatId != null && rawCatId.isNotEmpty)
            ? rawCatId
            : LocalCategory.otherExpenseCategoryId;
        final bucket = expenseBuckets.putIfAbsent(catId, _CategoryBucket.new);
        bucket.netCents += cents;
        bucket.count += 1;
        if (rawCatName != null && rawCatName.isNotEmpty) {
          fallbackNames.putIfAbsent(catId, () => rawCatName);
        }
      } else if (nature == 'income') {
        realIncomeCents += cents;
        final catId = (rawCatId != null && rawCatId.isNotEmpty)
            ? rawCatId
            : LocalCategory.otherIncomeCategoryId;
        final bucket = incomeBuckets.putIfAbsent(catId, _CategoryBucket.new);
        bucket.netCents += cents;
        bucket.count += 1;
        if (rawCatName != null && rawCatName.isNotEmpty) {
          fallbackNames.putIfAbsent(catId, () => rawCatName);
        }
      }
    }

    final netExpenseCents = math.max(0, grossExpenseCents - refundOffsetCents);
    final excessRefundCents = math.max(0, refundOffsetCents - grossExpenseCents);
    final netSavingsCents =
        realIncomeCents + refundOffsetCents - grossExpenseCents;

    // Build positive-only expense category ranking (guard division by zero).
    final positiveExpenseEntries = expenseBuckets.entries
        .where((e) => e.value.netCents > 0)
        .toList()
      ..sort((a, b) => b.value.netCents.compareTo(a.value.netCents));
    final positiveExpenseSum = positiveExpenseEntries.fold<int>(
      0,
      (sum, e) => sum + e.value.netCents,
    );

    final expenseCategories = <CashFlowCategory>[];
    final expenseCategoryCents = <String, int>{};
    final expenseCategoryCounts = <String, int>{};
    if (positiveExpenseSum > 0) {
      for (final entry in positiveExpenseEntries) {
        final catId = entry.key;
        final netCents = entry.value.netCents;
        final meta = categoryById[catId];
        final name = meta?.name ??
            fallbackNames[catId] ??
            LocalCategory.otherExpenseCategoryName;
        final percentage = (netCents / positiveExpenseSum) * 100.0;
        expenseCategoryCents[catId] = netCents;
        expenseCategoryCounts[catId] = entry.value.count;
        expenseCategories.add(
          CashFlowCategory(
            id: 'expense_$catId',
            name: name,
            side: CashFlowSide.expense,
            amount: netCents / 100.0,
            percentage: percentage,
            categoryId: catId,
            color: meta?.color ?? '#737373',
          ),
        );
      }
    }

    // Build positive-only income category ranking.
    final positiveIncomeEntries = incomeBuckets.entries
        .where((e) => e.value.netCents > 0)
        .toList()
      ..sort((a, b) => b.value.netCents.compareTo(a.value.netCents));
    final positiveIncomeSum = positiveIncomeEntries.fold<int>(
      0,
      (sum, e) => sum + e.value.netCents,
    );

    final incomeCategories = <CashFlowCategory>[];
    final incomeCategoryCents = <String, int>{};
    final incomeCategoryCounts = <String, int>{};
    if (positiveIncomeSum > 0) {
      for (final entry in positiveIncomeEntries) {
        final catId = entry.key;
        final cents = entry.value.netCents;
        final meta = categoryById[catId];
        final name = meta?.name ??
            fallbackNames[catId] ??
            LocalCategory.otherIncomeCategoryName;
        final percentage = (cents / positiveIncomeSum) * 100.0;
        incomeCategoryCents[catId] = cents;
        incomeCategoryCounts[catId] = entry.value.count;
        incomeCategories.add(
          CashFlowCategory(
            id: 'income_$catId',
            name: name,
            side: CashFlowSide.income,
            amount: cents / 100.0,
            percentage: percentage,
            categoryId: catId,
            color: meta?.color ?? '#078C52',
          ),
        );
      }
    }

    final report = CashFlowReport(
      currency: currency,
      startDate: range.start,
      endDate: range.end,
      income: realIncomeCents / 100.0,
      spending: netExpenseCents / 100.0,
      netSavings: netSavingsCents / 100.0,
      incomeCategories: incomeCategories,
      expenseCategories: expenseCategories,
    );

    return LocalCashFlowSummary(
      report: report,
      realIncomeCents: realIncomeCents,
      grossExpenseCents: grossExpenseCents,
      refundOffsetCents: refundOffsetCents,
      netExpenseCents: netExpenseCents,
      excessRefundCents: excessRefundCents,
      netSavingsCents: netSavingsCents,
      internalTransferCount: internalTransferCount,
      expenseCategoryCents: expenseCategoryCents,
      expenseCategoryCounts: expenseCategoryCounts,
      incomeCategoryCents: incomeCategoryCents,
      incomeCategoryCounts: incomeCategoryCounts,
    );
  }

  /// Queries transactions belonging to [categoryId] within [range] for category
  /// drill-down screens (including refunds that inherited the expense category).
  Future<List<OfflineTransaction>> getTransactionsForCategory({
    required CashFlowDateRange range,
    required String categoryId,
    required CashFlowSide side,
    String? accountId,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>[
      'date >= ?',
      'date <= ?',
      'COALESCE(excluded, 0) = 0',
      "(kind IS NULL OR kind NOT IN ('funds_movement', 'cc_payment', 'one_time'))",
      '(split_parent IS NULL OR split_parent = 0)',
    ];
    final whereArgs = <Object?>[range.startIso, range.endIso];

    if (accountId != null && accountId.isNotEmpty) {
      whereParts.add('account_id = ?');
      whereArgs.add(accountId);
    }

    if (side == CashFlowSide.expense) {
      if (categoryId == LocalCategory.otherExpenseCategoryId) {
        whereParts.add(
          "(category_id = ? OR (category_id IS NULL AND nature = 'expense' AND is_refund = 0))",
        );
        whereArgs.add(categoryId);
      } else {
        whereParts.add('category_id = ?');
        whereArgs.add(categoryId);
        whereParts.add("(nature = 'expense' OR is_refund = 1)");
      }
    } else {
      if (categoryId == LocalCategory.otherIncomeCategoryId) {
        whereParts.add(
          "(category_id = ? OR (category_id IS NULL AND nature = 'income' AND is_refund = 0))",
        );
        whereArgs.add(categoryId);
      } else {
        whereParts.add('category_id = ?');
        whereArgs.add(categoryId);
      }
      whereParts.add("nature = 'income' AND is_refund = 0");
    }

    final rows = await db.query(
      'transactions',
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
      orderBy:
          'date DESC, COALESCE(occurred_at, date || \'T00:00:00\') DESC, created_at DESC',
    );
    return rows.map(OfflineTransaction.fromDatabaseMap).toList(growable: false);
  }

  /// Queries all local transactions with optional account, date range, and
  /// keyword filters for the local ledger list/search views.
  Future<List<OfflineTransaction>> queryLocalTransactions({
    String? accountId,
    CashFlowDateRange? range,
    String? searchQuery,
    int? limit,
  }) async {
    final db = await _dbHelper.database;
    final whereParts = <String>[];
    final whereArgs = <Object?>[];

    if (accountId != null && accountId.isNotEmpty) {
      whereParts.add('account_id = ?');
      whereArgs.add(accountId);
    }
    if (range != null) {
      whereParts.add('date >= ? AND date <= ?');
      whereArgs.addAll([range.startIso, range.endIso]);
    }
    if (searchQuery != null && searchQuery.trim().isNotEmpty) {
      final like = '%${searchQuery.trim()}%';
      whereParts.add(
        '(name LIKE ? OR merchant_name LIKE ? OR product_desc LIKE ? OR category_name LIKE ? OR notes LIKE ? OR external_id LIKE ?)',
      );
      whereArgs.addAll([like, like, like, like, like, like]);
    }

    final rows = await db.query(
      'transactions',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy:
          'date DESC, COALESCE(occurred_at, date || \'T00:00:00\') DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(OfflineTransaction.fromDatabaseMap).toList(growable: false);
  }
}
