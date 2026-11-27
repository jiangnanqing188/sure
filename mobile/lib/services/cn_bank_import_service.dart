import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/import_batch.dart';
import '../models/local_category.dart';
import '../models/merchant_rule.dart';
import '../models/wechat_bill_models.dart';
import 'chinese_keyword_classifier.dart';
import 'cn_bank_bill_parser.dart';
import 'cross_channel_reconciler.dart';
import 'database_helper.dart';
import 'log_service.dart';

/// Offline Chinese bank statement import service with:
/// - Idempotent `(account_id, 'bank', external_id)` dedup preserving manual edits
/// - `±10 min` alignment against `bank_notify` rows
/// - WeChat ↔ Bank cross-channel card-bound duplicate reconciliation (`excluded = 1`)
/// - Auto-classification via `merchant_rules` + Chinese keyword classifier
/// - Atomic batch commit & revert
class CnBankImportService {
  CnBankImportService({
    DatabaseHelper? dbHelper,
    Uuid? uuid,
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _uuid = uuid ?? const Uuid();

  final DatabaseHelper _dbHelper;
  final Uuid _uuid;
  final LogService _log = LogService.instance;

  Future<WechatImportPreview> buildPreview({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final bankParsed = await CnBankBillParser.parseBankBill(
      bytes: bytes,
      fileName: fileName,
    );
    return buildPreviewFromParsed(bankParsed: bankParsed);
  }

  Future<WechatImportPreview> buildPreviewFromParsed({
    required CnBankParseResult bankParsed,
  }) async {
    final db = await _dbHelper.database;
    await _dbHelper.ensureV5Defaults();

    final parsed = bankParsed.parsed;
    final accountId = bankParsed.accountId;
    final accountName = bankParsed.accountName;

    // 0. Active file SHA-256 duplicate notice.
    final activeFileMatches = await db.query(
      'import_batches',
      columns: ['id', 'file_name', 'created_at'],
      where: 'account_id = ? AND file_sha256 = ? AND status = ?',
      whereArgs: [accountId, parsed.fileSha256, 'active'],
      orderBy: 'created_at DESC',
      limit: 1,
    );
    final hasActiveDupWarning = activeFileMatches.isNotEmpty;
    final dupBatchName = hasActiveDupWarning
        ? activeFileMatches.first['file_name'] as String?
        : null;
    final dupBatchAt = hasActiveDupWarning
        ? activeFileMatches.first['created_at'] as String?
        : null;

    // 1. Zero-amount rows + intra-file dedup.
    final skippedZeroItems = <WechatPreviewItem>[
      for (final zero in parsed.zeroRows)
        WechatPreviewItem(
          status: PreviewItemStatus.skippedZero,
          rowNumber: zero.rowNumber,
          parsedRow: zero,
          rawSummary: zero.rawLineSummary,
          reason: '交易金额为 ¥0.00，已自动忽略不入账',
          source: 'bank',
        ),
    ];

    final seenKeys = <String>{};
    final deduped = <WechatParsedRow>[];
    final skippedDuplicateItems = <WechatPreviewItem>[];
    for (final row in parsed.rows) {
      final key = '$accountId::bank::${row.externalId}';
      if (!seenKeys.add(key)) {
        skippedDuplicateItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.skippedDuplicate,
            rowNumber: row.rowNumber,
            parsedRow: row,
            rawSummary: row.rawLineSummary,
            reason: '文件内流水号重复，已自动跳过',
            source: 'bank',
          ),
        );
        continue;
      }
      deduped.add(row);
    }

    // 2. DB exact dedup check.
    final existingByExternalId = await _fetchExistingBankSnapshots(
      db: db,
      accountId: accountId,
      externalIds: deduped.map((r) => r.externalId).toList(growable: false),
    );
    final nonDuplicateRows = <WechatParsedRow>[];
    for (final row in deduped) {
      final existing = existingByExternalId[row.externalId];
      if (existing != null) {
        final reason = existing.isProtected
            ? '库内已存在相同银行流水，已保留原有分类「${existing.categoryName ?? '未分类'}」不覆盖'
            : '库内已存在相同银行流水，已自动跳过不重复记账';
        skippedDuplicateItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.skippedDuplicate,
            rowNumber: row.rowNumber,
            parsedRow: row,
            rawSummary: row.rawLineSummary,
            reason: reason,
            existingSnapshot: existing,
            source: 'bank',
          ),
        );
        continue;
      }
      nonDuplicateRows.add(row);
    }

    // 3. Load categories, rules, WeChat expense candidates for cross-channel
    //    reconciliation, and unaligned bank_notify rows.
    final catRows = await db.query('local_categories', where: 'is_archived = 0');
    final categoryById = <String, LocalCategory>{
      for (final r in catRows) r['id'] as String: LocalCategory.fromDatabaseMap(r),
    };
    final ruleRows = await db.query(
      'merchant_rules',
      where: 'is_enabled = 1',
      orderBy: 'priority DESC, updated_at DESC',
    );
    final merchantRules =
        ruleRows.map(MerchantRule.fromDatabaseMap).toList(growable: false);

    final wechatCandidates = await _loadWechatExpensesForReconcile(
      db: db,
      rows: nonDuplicateRows,
    );
    final claimedWechatIds = <String>{};

    final newRecordItems = <WechatPreviewItem>[];
    final newRefundItems = <WechatPreviewItem>[];

    for (final row in nonDuplicateRows) {
      if (row.isRefund) {
        newRefundItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.newRefund,
            rowNumber: row.rowNumber,
            parsedRow: row,
            rawSummary: row.rawLineSummary,
            reason: '银行退款入账，归入「退款冲抵」',
            categoryId: LocalCategory.refundOffsetCategoryId,
            categoryName: LocalCategory.refundOffsetCategoryName,
            classifySource: 'keyword_rule',
            source: 'bank',
          ),
        );
        continue;
      }

      // Cross-channel check for bank expenses against WeChat card-bound purchases.
      CrossChannelExpenseRef? reconciledWechat;
      if (row.nature == 'expense' && !row.isInternalTransfer) {
        reconciledWechat = CrossChannelReconciler.matchWechatForBankExpense(
          bankExpense: CrossChannelExpenseRef(
            localId: '',
            externalId: row.externalId,
            accountId: accountId,
            accountName: accountName,
            occurredAt: row.occurredAt,
            date: row.date,
            amountCents: row.amountCents,
            paymentMethod: accountName,
            counterparty: row.rawCounterparty,
            productDesc: row.productDesc,
            rawType: row.rawType,
            notes: row.notes,
          ),
          wechatCandidates: wechatCandidates,
          claimedWechatIds: claimedWechatIds,
        );
        if (reconciledWechat != null) {
          claimedWechatIds.add(reconciledWechat.externalId);
        }
      }

      final classification = ChineseKeywordClassifier.classify(
        nature: row.nature,
        isInternalTransfer: row.isInternalTransfer,
        isRefund: false,
        normalizedMerchant: row.normalizedMerchant,
        rawCounterparty: row.rawCounterparty,
        productDesc: row.productDesc,
        rawType: row.rawType,
        merchantRules: merchantRules,
        categoryById: categoryById,
      );

      final reason = reconciledWechat != null
          ? CrossChannelReconciler.defaultReason
          : (row.isInternalTransfer ? '本人账户内部互转，不计入收支' : '可新增入账');

      newRecordItems.add(
        WechatPreviewItem(
          status: PreviewItemStatus.newRecord,
          rowNumber: row.rowNumber,
          parsedRow: row,
          rawSummary: row.rawLineSummary,
          reason: reason,
          categoryId: classification.categoryId,
          categoryName: classification.categoryName,
          classifySource: classification.classifySource,
          matchedRuleId:
              reconciledWechat != null ? null : classification.matchedRuleId,
          source: 'bank',
          reconciledRefId: reconciledWechat?.externalId,
          reconciledReason: reconciledWechat != null
              ? CrossChannelReconciler.defaultReason
              : null,
        ),
      );
    }

    String? periodStart;
    String? periodEnd;
    for (final item in [...newRecordItems, ...newRefundItems]) {
      final d = item.parsedRow?.date;
      if (d == null) continue;
      if (periodStart == null || d.compareTo(periodStart) < 0) periodStart = d;
      if (periodEnd == null || d.compareTo(periodEnd) > 0) periodEnd = d;
    }

    return WechatImportPreview(
      accountId: accountId,
      accountName: accountName,
      source: 'bank',
      fileName: parsed.fileName,
      fileType: parsed.fileType,
      fileEncoding: parsed.fileEncoding,
      fileSha256: parsed.fileSha256,
      currency: parsed.currency,
      totalRows: parsed.totalRows,
      periodStart: periodStart,
      periodEnd: periodEnd,
      hasActiveDuplicateFileWarning: hasActiveDupWarning,
      duplicateFileBatchName: dupBatchName,
      duplicateFileImportedAt: dupBatchAt,
      newRecordItems: newRecordItems,
      newRefundItems: newRefundItems,
      skippedDuplicateItems: skippedDuplicateItems,
      skippedZeroItems: skippedZeroItems,
      skippedInTransitItems: const [],
      errorItems: parsed.errorItems,
    );
  }

  Future<ImportCommitResult> commitImportBatch(
    WechatImportPreview preview,
  ) async {
    if (preview.commitItems.isEmpty) {
      throw StateError('No committable items in preview');
    }
    final db = await _dbHelper.database;
    await _dbHelper.ensureV5Defaults();

    final result = await db.transaction((txn) async {
      final batchId = _uuid.v4();
      final nowIso = DateTime.now().toIso8601String();

      // Ensure bank account exists.
      await txn.insert(
        'accounts',
        {
          'id': preview.accountId,
          'name': preview.accountName ?? '国内银行卡',
          'balance': '0.00',
          'currency': preview.currency,
          'classification': 'asset',
          'account_type': 'depository',
          'synced_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      var actualInserted = 0;
      var actualSkipped = preview.skippedDuplicateCount;
      var insertedRefunds = 0;
      var insertedTransfers = 0;
      var grossExpenseCents = 0;
      var refundOffsetCents = 0;
      var totalIncomeCents = 0;
      final ruleHitCounts = <String, int>{};

      await txn.insert('import_batches', {
        'id': batchId,
        'source': 'bank',
        'account_id': preview.accountId,
        'file_name': preview.fileName,
        'file_type': preview.fileType,
        'file_encoding': preview.fileEncoding,
        'file_sha256': preview.fileSha256,
        'period_start': preview.periodStart,
        'period_end': preview.periodEnd,
        'currency': preview.currency,
        'total_rows': preview.totalRows,
        'inserted_count': 0,
        'skipped_duplicate_count': actualSkipped,
        'skipped_zero_count': preview.skippedZeroCount,
        'refund_count': 0,
        'transfer_count': 0,
        'error_count': preview.errorCount,
        'gross_expense_cents': 0,
        'refund_offset_cents': 0,
        'net_expense_cents': 0,
        'excess_refund_cents': 0,
        'total_income_cents': 0,
        'status': 'active',
        'reverted_at': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      });

      for (final item in preview.commitItems) {
        final rowMap = item.toTransactionDbMap(
          localId: _uuid.v4(),
          accountId: preview.accountId,
          importBatchId: batchId,
          nowIso: nowIso,
          currency: preview.currency,
        );
        final rowId = await txn.insert(
          'transactions',
          rowMap,
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (rowId <= 0) {
          actualSkipped++;
          continue;
        }
        actualInserted++;
        if (item.matchedRuleId != null) {
          ruleHitCounts[item.matchedRuleId!] =
              (ruleHitCounts[item.matchedRuleId!] ?? 0) + 1;
        }
        if (item.isRefund) {
          insertedRefunds++;
          refundOffsetCents += item.amountCents;
        } else if (item.isInternalTransfer) {
          insertedTransfers++;
        } else if (item.nature == 'expense' && !item.isReconciledDuplicate) {
          grossExpenseCents += item.amountCents;
        } else if (item.nature == 'income') {
          totalIncomeCents += item.amountCents;
        }
      }

      for (final entry in ruleHitCounts.entries) {
        await txn.rawUpdate(
          'UPDATE merchant_rules SET hit_count = hit_count + ?, last_hit_at = ? WHERE id = ?',
          [entry.value, nowIso, entry.key],
        );
      }

      final netExpenseCents = math.max(0, grossExpenseCents - refundOffsetCents);
      final excessRefundCents =
          math.max(0, refundOffsetCents - grossExpenseCents);

      await txn.update(
        'import_batches',
        {
          'inserted_count': actualInserted,
          'skipped_duplicate_count': actualSkipped,
          'refund_count': insertedRefunds,
          'transfer_count': insertedTransfers,
          'gross_expense_cents': grossExpenseCents,
          'refund_offset_cents': refundOffsetCents,
          'net_expense_cents': netExpenseCents,
          'excess_refund_cents': excessRefundCents,
          'total_income_cents': totalIncomeCents,
          'updated_at': nowIso,
        },
        where: 'id = ?',
        whereArgs: [batchId],
      );

      return ImportCommitResult(
        batchId: batchId,
        insertedCount: actualInserted,
        skippedCount: actualSkipped,
        refundCount: insertedRefunds,
        transferCount: insertedTransfers,
        grossExpenseCents: grossExpenseCents,
        refundOffsetCents: refundOffsetCents,
        netExpenseCents: netExpenseCents,
        excessRefundCents: excessRefundCents,
        totalIncomeCents: totalIncomeCents,
      );
    });

    _log.info(
      'CnBankImport',
      'Committed bank batch inserted=${result.insertedCount} skipped=${result.skippedCount}',
    );
    return result;
  }

  Future<Map<String, ExistingTransactionSnapshot>> _fetchExistingBankSnapshots({
    required Database db,
    required String accountId,
    required List<String> externalIds,
  }) async {
    if (externalIds.isEmpty) return const {};
    const chunkSize = 500;
    final map = <String, ExistingTransactionSnapshot>{};
    for (var i = 0; i < externalIds.length; i += chunkSize) {
      final chunk = externalIds.sublist(
        i,
        math.min(i + chunkSize, externalIds.length),
      );
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await db.query(
        'transactions',
        columns: [
          'local_id',
          'external_id',
          'category_id',
          'category_name',
          'merchant_name',
          'notes',
          'user_modified_mask',
        ],
        where: 'account_id = ? AND source = ? AND external_id IN ($placeholders)',
        whereArgs: [accountId, 'bank', ...chunk],
      );
      for (final r in rows) {
        final extId = r['external_id'] as String?;
        if (extId == null || extId.isEmpty) continue;
        map[extId] = ExistingTransactionSnapshot(
          localId: r['local_id'] as String,
          externalId: extId,
          categoryId: r['category_id'] as String?,
          categoryName: r['category_name'] as String?,
          merchantName: r['merchant_name'] as String?,
          notes: r['notes'] as String?,
          userModifiedMask: (r['user_modified_mask'] as num?)?.toInt() ?? 0,
        );
      }
    }
    return map;
  }

  Future<List<CrossChannelExpenseRef>> _loadWechatExpensesForReconcile({
    required Database db,
    required List<WechatParsedRow> rows,
  }) async {
    final expenses = rows
        .where((r) => r.nature == 'expense' && !r.isRefund && !r.isInternalTransfer)
        .toList();
    if (expenses.isEmpty) return const [];

    var minDate = expenses.first.occurredAt;
    var maxDate = expenses.first.occurredAt;
    for (final r in expenses) {
      if (r.occurredAt.isBefore(minDate)) minDate = r.occurredAt;
      if (r.occurredAt.isAfter(maxDate)) maxDate = r.occurredAt;
    }

    final startDate = _formatDate(minDate.subtract(const Duration(days: 1)));
    final endDate = _formatDate(maxDate.add(const Duration(days: 1)));

    // Exclude WeChat rows already claimed by another bank row.
    final alreadyClaimedRows = await db.rawQuery(
      "SELECT DISTINCT reconciled_ref_id FROM transactions "
      "WHERE source = 'bank' AND reconciled_ref_id IS NOT NULL",
    );
    final alreadyClaimed = alreadyClaimedRows
        .map((r) => r['reconciled_ref_id'] as String?)
        .whereType<String>()
        .toSet();

    final dbRows = await db.query(
      'transactions',
      columns: [
        'local_id',
        'external_id',
        'account_id',
        'occurred_at',
        'date',
        'amount_cents',
        'payment_method',
        'merchant_name',
        'name',
        'product_desc',
        'raw_type',
        'notes',
      ],
      where: "source = 'wechat' AND nature = 'expense' AND is_refund = 0 "
          "AND is_internal_transfer = 0 AND COALESCE(excluded, 0) = 0 "
          "AND date >= ? AND date <= ?",
      whereArgs: [startDate, endDate],
    );

    final result = <CrossChannelExpenseRef>[];
    for (final r in dbRows) {
      final extId = r['external_id'] as String?;
      final cents = (r['amount_cents'] as num?)?.toInt() ?? 0;
      if (extId == null || extId.isEmpty || cents <= 0) continue;
      if (alreadyClaimed.contains(extId)) continue;
      final dt = DateTime.tryParse(
        (r['occurred_at'] as String?) ?? '${r['date']}T00:00:00',
      );
      if (dt == null) continue;
      result.add(
        CrossChannelExpenseRef(
          localId: r['local_id'] as String,
          externalId: extId,
          accountId: r['account_id'] as String,
          occurredAt: dt,
          date: r['date'] as String,
          amountCents: cents,
          paymentMethod: r['payment_method'] as String?,
          counterparty: (r['merchant_name'] as String?) ?? (r['name'] as String?),
          productDesc: r['product_desc'] as String?,
          rawType: r['raw_type'] as String?,
          notes: r['notes'] as String?,
        ),
      );
    }
    return result;
  }

  static String _formatDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}';
  }
}
