import 'dart:math' as math;
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/import_batch.dart';
import '../models/local_category.dart';
import '../models/merchant_rule.dart';
import '../models/offline_transaction.dart';
import '../models/wechat_bill_models.dart';
import '../utils/wechat_amount_utils.dart';
import 'chinese_keyword_classifier.dart';
import 'cross_channel_reconciler.dart';
import 'database_helper.dart';
import 'log_service.dart';
import 'merchant_normalizer.dart';
import 'refund_matcher.dart';
import 'wechat_bill_parser.dart';

class _CommittedExpenseRef {
  final String refId;
  final DateTime occurredAt;
  final String createdAtIso;
  final int amountCents;
  final String? normalizedMerchant;
  final String? merchantOrderId;
  final String? paymentMethod;
  final String? rawStatus;
  final String? categoryId;
  final String? categoryName;
  final String? classifySource;

  const _CommittedExpenseRef({
    required this.refId,
    required this.occurredAt,
    required this.createdAtIso,
    required this.amountCents,
    this.normalizedMerchant,
    this.merchantOrderId,
    this.paymentMethod,
    this.rawStatus,
    this.categoryId,
    this.categoryName,
    this.classifySource,
  });

  RefundExpenseCandidate toCandidate() => RefundExpenseCandidate(
        refId: refId,
        occurredAt: occurredAt,
        createdAtIso: createdAtIso,
        amountCents: amountCents,
        normalizedMerchant: normalizedMerchant,
        merchantOrderId: merchantOrderId,
        rawStatus: rawStatus,
        categoryId: categoryId,
        categoryName: categoryName,
        classifySource: classifySource,
      );
}

class WechatImportService {
  WechatImportService({
    DatabaseHelper? dbHelper,
    Uuid? uuid,
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _uuid = uuid ?? const Uuid();

  final DatabaseHelper _dbHelper;
  final Uuid _uuid;
  final LogService _log = LogService.instance;

  /// Dry-Run pipeline: decodes, parses, checks active duplicate file & per-ID
  /// dedup against SQLite, classifies, and matches refunds without writing DB.
  Future<WechatImportPreview> buildPreview({
    required Uint8List bytes,
    required String fileName,
    String accountId = DatabaseHelper.defaultWechatAccountId,
  }) async {
    final parsed = await WechatBillParser.parseWechatBill(
      bytes: bytes,
      fileName: fileName,
    );
    return buildPreviewFromParsed(parsed: parsed, accountId: accountId);
  }

  /// Synchronous/testable Dry-Run entry accepting an already parsed bill.
  Future<WechatImportPreview> buildPreviewFromParsed({
    required WechatParseResult parsed,
    String accountId = DatabaseHelper.defaultWechatAccountId,
  }) async {
    final db = await _dbHelper.database;

    // Step 0: Active file SHA-256 duplicate notice (ignores reverted batches).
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

    // Step 1: Intra-file dedup & zero-amount collection.
    final skippedZeroItems = <WechatPreviewItem>[
      for (final zero in parsed.zeroRows)
        WechatPreviewItem(
          status: PreviewItemStatus.skippedZero,
          rowNumber: zero.rowNumber,
          parsedRow: zero,
          rawSummary: zero.rawLineSummary,
          reason: '交易金额为 ¥0.00，已自动忽略不入账',
        ),
    ];

    final seenKeys = <String>{};
    final dedupedCandidates = <WechatParsedRow>[];
    final skippedDuplicateItems = <WechatPreviewItem>[];

    for (final row in parsed.rows) {
      final key = '$accountId::wechat::${row.externalId}';
      if (!seenKeys.add(key)) {
        skippedDuplicateItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.skippedDuplicate,
            rowNumber: row.rowNumber,
            parsedRow: row,
            rawSummary: row.rawLineSummary,
            reason: '文件内交易单号重复，已自动跳过',
          ),
        );
        continue;
      }
      dedupedCandidates.add(row);
    }

    // Step 2: Chunked DB lookup (<= 500 parameters per query).
    final existingByExternalId = await _fetchExistingSnapshots(
      db: db,
      accountId: accountId,
      externalIds: dedupedCandidates.map((r) => r.externalId).toList(),
    );

    final nonDuplicateRows = <WechatParsedRow>[];
    for (final row in dedupedCandidates) {
      final existing = existingByExternalId[row.externalId];
      if (existing != null) {
        final reason = existing.isProtected
            ? '库内已存在相同单号，已保留您原有的分类「${existing.categoryName ?? '未分类'}」及手工修改不覆盖'
            : '库内已存在相同单号，已自动跳过不重复记账';
        skippedDuplicateItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.skippedDuplicate,
            rowNumber: row.rowNumber,
            parsedRow: row,
            rawSummary: row.rawLineSummary,
            reason: reason,
            existingSnapshot: existing,
          ),
        );
        continue;
      }
      nonDuplicateRows.add(row);
    }

    // Step 3: Load categories, merchant rules, and pending notification rows
    // that can be upgraded in-place by formal WeChat bill rows (±10 min window).
    final categories = await _loadLocalCategories(db);
    final categoryById = {for (final c in categories) c.id: c};
    final merchantRules = await _loadMerchantRules(db);
    final unalignedNotifyRows = await _loadWechatNotifyCandidates(
      db: db,
      accountId: accountId,
      rows: nonDuplicateRows,
    );
    final claimedNotifyIds = <String>{};

    final newRecordItems = <WechatPreviewItem>[];
    final batchExpenseCandidates = <RefundExpenseCandidate>[];
    final pendingRefundRows = <WechatParsedRow>[];

    for (final row in nonDuplicateRows) {
      if (row.isRefund) {
        pendingRefundRows.add(row);
        continue;
      }

      final alignedNotify = _matchUnalignedNotify(
        row: row,
        candidates: unalignedNotifyRows,
        claimedIds: claimedNotifyIds,
      );
      if (alignedNotify != null) {
        claimedNotifyIds.add(alignedNotify.localId);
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

      final keepManualCategory =
          alignedNotify != null && (alignedNotify.userModifiedMask & 0x01) != 0;
      final resolvedCategoryId = keepManualCategory
          ? (alignedNotify.categoryId ?? classification.categoryId)
          : classification.categoryId;
      final resolvedCategoryName = keepManualCategory
          ? (alignedNotify.categoryName ?? classification.categoryName)
          : classification.categoryName;
      final resolvedClassifySource =
          keepManualCategory ? 'manual' : classification.classifySource;

      final reason = alignedNotify != null
          ? (keepManualCategory
              ? '已对齐即时通知记录，将补全正式单号并保留您的手工分类（不重复记账）'
              : '已对齐即时通知记录，将补全正式单号与详情（不重复记账）')
          : (row.isInternalTransfer ? '内部资金互转，不计入收支' : '可新增入账');

      final item = WechatPreviewItem(
        status: PreviewItemStatus.newRecord,
        rowNumber: row.rowNumber,
        parsedRow: row,
        rawSummary: row.rawLineSummary,
        reason: reason,
        categoryId: resolvedCategoryId,
        categoryName: resolvedCategoryName,
        classifySource: resolvedClassifySource,
        matchedRuleId: keepManualCategory ? null : classification.matchedRuleId,
        alignedNotifyLocalId: alignedNotify?.localId,
      );
      newRecordItems.add(item);

      if (row.nature == 'expense' && !row.isInternalTransfer) {
        batchExpenseCandidates.add(
          RefundExpenseCandidate(
            refId: row.externalId,
            occurredAt: row.occurredAt,
            createdAtIso: row.occurredAtIso,
            amountCents: row.amountCents,
            normalizedMerchant: row.normalizedMerchant,
            merchantOrderId: row.merchantOrderId,
            rawStatus: row.rawStatus,
            categoryId: resolvedCategoryId,
            categoryName: resolvedCategoryName,
            classifySource: resolvedClassifySource,
          ),
        );
      }
    }

    // Step 3b: Match refund rows against same-batch expenses + 90-day DB history.
    final newRefundItems = <WechatPreviewItem>[];
    if (pendingRefundRows.isNotEmpty) {
      final dbExpenseContext = await _loadHistoricalExpensesForRefunds(
        db: db,
        accountId: accountId,
        refundRows: pendingRefundRows,
      );
      final allCandidates = <RefundExpenseCandidate>[
        ...batchExpenseCandidates,
        ...dbExpenseContext.candidates,
      ];
      final remainingByRefId = <String, int>{
        for (final c in batchExpenseCandidates) c.refId: c.amountCents,
        ...dbExpenseContext.remainingRefundableByRefId,
      };

      // Process refunds chronologically so earlier refunds consume quota first.
      final orderedRefunds = List<WechatParsedRow>.of(pendingRefundRows)
        ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

      for (final refund in orderedRefunds) {
        final alignedNotify = _matchUnalignedNotify(
          row: refund,
          candidates: unalignedNotifyRows,
          claimedIds: claimedNotifyIds,
        );
        if (alignedNotify != null) {
          claimedNotifyIds.add(alignedNotify.localId);
        }

        final match = RefundMatcher.matchAndAllocate(
          refund: RefundMatchRequest(
            occurredAt: refund.occurredAt,
            amountCents: refund.amountCents,
            normalizedMerchant: refund.normalizedMerchant,
            merchantOrderId: refund.merchantOrderId,
            productDesc: refund.productDesc,
          ),
          candidates: allCandidates,
          remainingRefundableByRefId: remainingByRefId,
        );

        final keepManualCategory =
            alignedNotify != null && (alignedNotify.userModifiedMask & 0x01) != 0;
        final resolvedCatId = keepManualCategory
            ? (alignedNotify.categoryId ??
                match?.categoryId ??
                LocalCategory.refundOffsetCategoryId)
            : (match?.categoryId ?? LocalCategory.refundOffsetCategoryId);
        final resolvedCatName = keepManualCategory
            ? (alignedNotify.categoryName ??
                match?.categoryName ??
                LocalCategory.refundOffsetCategoryName)
            : (match?.categoryName ?? LocalCategory.refundOffsetCategoryName);

        newRefundItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.newRefund,
            rowNumber: refund.rowNumber,
            parsedRow: refund,
            rawSummary: refund.rawLineSummary,
            reason: alignedNotify != null
                ? '已对齐即时退款通知，补全正式单号（不重复记账）'
                : (match != null
                    ? '已关联原消费，冲抵「${match.categoryName}」支出'
                    : '未关联到原消费单，归入「退款冲抵」'),
            categoryId: resolvedCatId,
            categoryName: resolvedCatName,
            classifySource:
                keepManualCategory ? 'manual' : (match?.classifySource ?? 'keyword_rule'),
            refundRefId: match?.refundRefId,
            alignedNotifyLocalId: alignedNotify?.localId,
          ),
        );
      }
    }

    String? periodStart;
    String? periodEnd;
    for (final item in [...newRecordItems, ...newRefundItems]) {
      final d = item.parsedRow?.date;
      if (d == null) continue;
      if (periodStart == null || d.compareTo(periodStart) < 0) {
        periodStart = d;
      }
      if (periodEnd == null || d.compareTo(periodEnd) > 0) {
        periodEnd = d;
      }
    }

    return WechatImportPreview(
      accountId: accountId,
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
      skippedInTransitItems: parsed.skippedInTransitItems,
      errorItems: parsed.errorItems,
    );
  }

  /// Atomically commits [preview.commitItems] in a single SQLite transaction,
  /// using `ConflictAlgorithm.ignore` (NEVER `replace`) and running Step 2.5
  /// reverse-relinking of unlinked historical refunds when original expenses are
  /// newly committed.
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
      var actualInserted = 0;
      var actualSkipped = preview.skippedDuplicateCount;
      var insertedRefunds = 0;
      var insertedTransfers = 0;
      var grossExpenseCents = 0;
      var refundOffsetCents = 0;
      var totalIncomeCents = 0;
      final insertedExpenses = <_CommittedExpenseRef>[];
      final ruleHitCounts = <String, int>{};

      // 1. Insert placeholder batch record.
      await txn.insert('import_batches', {
        'id': batchId,
        'source': 'wechat',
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

      // 2. Insert row-by-row with ConflictAlgorithm.ignore (never replace),
      //    or upgrade an aligned `wechat_notify` row in place while preserving
      //    any fields protected by `user_modified_mask`.
      for (final item in preview.commitItems) {
        if (item.alignedNotifyLocalId != null) {
          final upgraded = await _upgradeAlignedNotifyInTxn(
            txn: txn,
            notifyLocalId: item.alignedNotifyLocalId!,
            item: item,
            importBatchId: batchId,
            nowIso: nowIso,
          );
          if (upgraded) {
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
            } else if (item.nature == 'expense') {
              grossExpenseCents += item.amountCents;
              final parsedRow = item.parsedRow;
              if (parsedRow != null && parsedRow.externalId.isNotEmpty) {
                insertedExpenses.add(
                  _CommittedExpenseRef(
                    refId: parsedRow.externalId,
                    occurredAt: parsedRow.occurredAt,
                    createdAtIso: nowIso,
                    amountCents: parsedRow.amountCents,
                    normalizedMerchant: parsedRow.normalizedMerchant,
                    merchantOrderId: parsedRow.merchantOrderId,
                    paymentMethod: parsedRow.paymentMethod,
                    rawStatus: parsedRow.rawStatus,
                    categoryId: item.categoryId,
                    categoryName: item.categoryName,
                    classifySource: item.classifySource,
                  ),
                );
              }
            } else if (item.nature == 'income') {
              totalIncomeCents += item.amountCents;
            }
            continue;
          }
        }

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
        } else if (item.nature == 'expense') {
          grossExpenseCents += item.amountCents;
          final parsedRow = item.parsedRow;
          if (parsedRow != null && parsedRow.externalId.isNotEmpty) {
            insertedExpenses.add(
              _CommittedExpenseRef(
                refId: parsedRow.externalId,
                occurredAt: parsedRow.occurredAt,
                createdAtIso: nowIso,
                amountCents: parsedRow.amountCents,
                normalizedMerchant: parsedRow.normalizedMerchant,
                merchantOrderId: parsedRow.merchantOrderId,
                paymentMethod: parsedRow.paymentMethod,
                rawStatus: parsedRow.rawStatus,
                categoryId: item.categoryId,
                categoryName: item.categoryName,
                classifySource: item.classifySource,
              ),
            );
          }
        } else if (item.nature == 'income') {
          totalIncomeCents += item.amountCents;
        }
      }

      // Update hit counts for actually committed rule matches.
      for (final entry in ruleHitCounts.entries) {
        await txn.rawUpdate(
          'UPDATE merchant_rules '
          'SET hit_count = hit_count + ?, last_hit_at = ? '
          'WHERE id = ?',
          [entry.value, nowIso, entry.key],
        );
      }

      // 2.5 Reverse-relink unlinked refunds (covers B1 revert+reimport &
      // refund-imported-before-original-expense scenarios).
      if (insertedExpenses.isNotEmpty) {
        await _relinkUnlinkedRefundsInTxn(
          txn: txn,
          accountId: preview.accountId,
          insertedExpenses: insertedExpenses,
          nowIso: nowIso,
        );
        // 2.6 Reverse cross-channel reconcile: when bank bills were imported
        // before WeChat bills, mark matching bank rows as reconciled duplicates
        // so card-bound WeChat purchases are counted only once.
        await _reconcileExistingBankRowsInTxn(
          txn: txn,
          insertedExpenses: insertedExpenses,
          nowIso: nowIso,
        );
      }

      final netExpenseCents = math.max(0, grossExpenseCents - refundOffsetCents);
      final excessRefundCents =
          math.max(0, refundOffsetCents - grossExpenseCents);

      // 3. Finalize batch summary counts.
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
      'WechatImport',
      'Committed import batch inserted=${result.insertedCount} skipped=${result.skippedCount}',
    );
    return result;
  }

  /// Step 2.5: Inside the commit transaction, scans unlinked refunds in the
  /// 90-day window following newly committed expenses and restores their
  /// `refund_ref_id` (and category if not locked by `user_modified_mask & 0x01`).
  Future<void> _relinkUnlinkedRefundsInTxn({
    required Transaction txn,
    required String accountId,
    required List<_CommittedExpenseRef> insertedExpenses,
    required String nowIso,
  }) async {
    var minExpenseTime = insertedExpenses.first.occurredAt;
    var maxExpenseTime = insertedExpenses.first.occurredAt;
    for (final exp in insertedExpenses) {
      if (exp.occurredAt.isBefore(minExpenseTime)) {
        minExpenseTime = exp.occurredAt;
      }
      if (exp.occurredAt.isAfter(maxExpenseTime)) {
        maxExpenseTime = exp.occurredAt;
      }
    }
    final maxWindowEnd = maxExpenseTime.add(RefundMatcher.maxLookback);

    final unlinkedRows = await txn.query(
      'transactions',
      columns: [
        'local_id',
        'occurred_at',
        'date',
        'amount_cents',
        'merchant_name',
        'name',
        'merchant_order_id',
        'product_desc',
        'user_modified_mask',
      ],
      where: 'account_id = ? AND is_refund = 1 AND refund_ref_id IS NULL '
          'AND COALESCE(occurred_at, date || \'T00:00:00\') >= ? '
          'AND COALESCE(occurred_at, date || \'T00:00:00\') <= ?',
      whereArgs: [
        accountId,
        _formatIsoDateTime(minExpenseTime),
        _formatIsoDateTime(maxWindowEnd),
      ],
      orderBy: 'COALESCE(occurred_at, date || \'T00:00:00\') ASC, created_at ASC',
    );
    if (unlinkedRows.isEmpty) return;

    // Initialize remaining refundable balance for newly committed expenses,
    // subtracting any refunds already linked to them (including Step 2).
    final remainingByRefId = <String, int>{};
    final expRefIds = insertedExpenses.map((e) => e.refId).toList();
    final alreadyLinkedSums = await _queryAlreadyRefundedSums(
      db: txn,
      accountId: accountId,
      refIds: expRefIds,
    );
    for (final exp in insertedExpenses) {
      final used = alreadyLinkedSums[exp.refId] ?? 0;
      remainingByRefId[exp.refId] = math.max(0, exp.amountCents - used);
    }

    final candidates = insertedExpenses.map((e) => e.toCandidate()).toList();

    for (final refundRow in unlinkedRows) {
      final amountCents = (refundRow['amount_cents'] as num?)?.toInt() ?? 0;
      if (amountCents <= 0) continue;

      final occurredStr = (refundRow['occurred_at'] as String?) ??
          '${refundRow['date']}T00:00:00';
      final refundOccurredAt = DateTime.tryParse(occurredStr);
      if (refundOccurredAt == null) continue;

      final normalizedMerchant = MerchantNormalizer.normalize(
        (refundRow['merchant_name'] as String?) ??
            (refundRow['name'] as String?),
      );

      final match = RefundMatcher.matchAndAllocate(
        refund: RefundMatchRequest(
          occurredAt: refundOccurredAt,
          amountCents: amountCents,
          normalizedMerchant: normalizedMerchant,
          merchantOrderId: refundRow['merchant_order_id'] as String?,
          productDesc: refundRow['product_desc'] as String?,
        ),
        candidates: candidates,
        remainingRefundableByRefId: remainingByRefId,
      );
      if (match == null) continue;

      final mask = (refundRow['user_modified_mask'] as num?)?.toInt() ?? 0;
      final updateMap = <String, Object?>{
        'refund_ref_id': match.refundRefId,
        'updated_at': nowIso,
      };
      // Respect user category lock (bit 0x01): only restore category if unlocked.
      if ((mask & OfflineTransaction.maskCategory) == 0) {
        updateMap['category_id'] = match.categoryId;
        updateMap['category_name'] = match.categoryName;
        updateMap['classify_source'] = match.classifySource;
      }

      await txn.update(
        'transactions',
        updateMap,
        where: 'local_id = ?',
        whereArgs: [refundRow['local_id'] as String],
      );
    }
  }

  /// Counts user-modified records (`user_modified_mask & 0x0F != 0`) inside
  /// [batchId] before showing the revert confirmation dialog.
  Future<int> countModifiedInBatch(String batchId) async {
    final db = await _dbHelper.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions '
      'WHERE import_batch_id = ? AND (user_modified_mask & 15) != 0',
      [batchId],
    );
    return (rows.first['cnt'] as num?)?.toInt() ?? 0;
  }

  /// Atomically reverts [batchId], cleaning any cross-batch orphan
  /// `refund_ref_id` pointers before deleting rows strictly scoped to
  /// `import_batch_id = batchId`. Preserves `merchant_rules`.
  Future<RevertBatchResult> revertImportBatch(String batchId) async {
    final db = await _dbHelper.database;
    return await db.transaction((txn) async {
      final batches = await txn.query(
        'import_batches',
        where: 'id = ?',
        whereArgs: [batchId],
        limit: 1,
      );
      if (batches.isEmpty) {
        throw StateError('Import batch not found: $batchId');
      }
      final batch = batches.first;
      if (batch['status'] != 'active') {
        return RevertBatchResult(
          batchId: batchId,
          deletedCount: 0,
          alreadyReverted: true,
        );
      }

      final nowIso = DateTime.now().toIso8601String();

      // 1. Collect external_id and local_id values from this batch before delete.
      final toDeleteRows = await txn.query(
        'transactions',
        columns: ['local_id', 'external_id'],
        where: 'import_batch_id = ?',
        whereArgs: [batchId],
      );
      final refCandidates = <String>{
        for (final r in toDeleteRows) ...[
          if (r['external_id'] != null &&
              (r['external_id'] as String).isNotEmpty)
            r['external_id'] as String,
          if (r['local_id'] != null && (r['local_id'] as String).isNotEmpty)
            r['local_id'] as String,
        ],
      }.toList(growable: false);

      // 2. Clean cross-batch/manual dangling refund_ref_id references in chunks.
      if (refCandidates.isNotEmpty) {
        const chunkSize = 400;
        for (var i = 0; i < refCandidates.length; i += chunkSize) {
          final chunk = refCandidates.sublist(
            i,
            math.min(i + chunkSize, refCandidates.length),
          );
          final placeholders = List.filled(chunk.length, '?').join(', ');

          // 2a. Reset inherited category back to '退款冲抵' only if NOT locked.
          await txn.rawUpdate(
            '''
            UPDATE transactions
            SET category_id = ?,
                category_name = ?,
                classify_source = 'keyword_rule',
                updated_at = ?
            WHERE (import_batch_id IS NULL OR import_batch_id != ?)
              AND refund_ref_id IN ($placeholders)
              AND (user_modified_mask & 1) = 0
            ''',
            [
              LocalCategory.refundOffsetCategoryId,
              LocalCategory.refundOffsetCategoryName,
              nowIso,
              batchId,
              ...chunk,
            ],
          );

          // 2b. Always clear dangling refund_ref_id so no orphan ref remains.
          await txn.rawUpdate(
            '''
            UPDATE transactions
            SET refund_ref_id = NULL,
                updated_at = ?
            WHERE (import_batch_id IS NULL OR import_batch_id != ?)
              AND refund_ref_id IN ($placeholders)
            ''',
            [nowIso, batchId, ...chunk],
          );

          // 2c. Restore bank rows that were reconciled against WeChat rows
          // deleted by this revert (respecting user accounting flag lock 0x08).
          await txn.rawUpdate(
            '''
            UPDATE transactions
            SET reconciled_ref_id = NULL,
                reconciled_reason = NULL,
                excluded = CASE WHEN (user_modified_mask & 8) = 0 THEN 0 ELSE excluded END,
                kind = CASE WHEN (user_modified_mask & 8) = 0 THEN 'standard' ELSE kind END,
                updated_at = ?
            WHERE (import_batch_id IS NULL OR import_batch_id != ?)
              AND reconciled_ref_id IN ($placeholders)
            ''',
            [nowIso, batchId, ...chunk],
          );
        }
      }

      // 3. Delete strictly rows belonging to this batch.
      final deletedCount = await txn.delete(
        'transactions',
        where: 'import_batch_id = ?',
        whereArgs: [batchId],
      );

      // 4. Mark batch reverted.
      await txn.update(
        'import_batches',
        {
          'status': 'reverted',
          'reverted_at': nowIso,
          'updated_at': nowIso,
        },
        where: 'id = ?',
        whereArgs: [batchId],
      );

      return RevertBatchResult(
        batchId: batchId,
        deletedCount: deletedCount,
        alreadyReverted: false,
      );
    });
  }

  Future<List<ImportBatch>> getImportBatches({String? accountId}) async {
    final db = await _dbHelper.database;
    final rows = accountId != null
        ? await db.query(
            'import_batches',
            where: 'account_id = ?',
            whereArgs: [accountId],
            orderBy: 'created_at DESC',
          )
        : await db.query('import_batches', orderBy: 'created_at DESC');
    return rows.map(ImportBatch.fromDatabaseMap).toList(growable: false);
  }

  Future<List<LocalCategory>> getLocalCategories({
    String? direction,
    bool includeArchived = false,
  }) async {
    final db = await _dbHelper.database;
    return _loadLocalCategories(
      db,
      direction: direction,
      includeArchived: includeArchived,
    );
  }

  Future<List<MerchantRule>> getMerchantRules({
    bool onlyEnabled = false,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'merchant_rules',
      where: onlyEnabled ? 'is_enabled = 1' : null,
      orderBy: 'priority DESC, updated_at DESC',
    );
    return rows.map(MerchantRule.fromDatabaseMap).toList(growable: false);
  }

  Future<void> setMerchantRuleEnabled(String ruleId, bool enabled) async {
    final db = await _dbHelper.database;
    await db.update(
      'merchant_rules',
      {
        'is_enabled': enabled ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [ruleId],
    );
  }

  Future<void> deleteMerchantRule(String ruleId) async {
    final db = await _dbHelper.database;
    await db.delete('merchant_rules', where: 'id = ?', whereArgs: [ruleId]);
  }

  /// Persists a user's manual edit on a local transaction (Page 5), sets the
  /// appropriate protection bits in `user_modified_mask`, and optionally
  /// upserts a `merchant_rules` memory rule via `UPDATE -> INSERT` (preserving
  /// existing `id`, `created_at`, and `hit_count` — never `INSERT OR REPLACE`).
  Future<OfflineTransaction> updateTransactionCategoryAndDetails({
    required String localId,
    required LocalCategory newCategory,
    String? newName,
    String? newNotes,
    bool updateNotes = false,
    bool rememberMerchant = true,
  }) async {
    final db = await _dbHelper.database;
    return await db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      if (rows.isEmpty) {
        throw StateError('Transaction not found: $localId');
      }

      final existing = OfflineTransaction.fromDatabaseMap(rows.first);
      final nowIso = DateTime.now().toIso8601String();
      var mask = existing.userModifiedMask | OfflineTransaction.maskCategory;

      final updates = <String, Object?>{
        'category_id': newCategory.id,
        'category_name': newCategory.name,
        'classify_source': 'manual',
        'updated_at': nowIso,
      };

      if (newName != null && newName.trim().isNotEmpty && newName != existing.name) {
        updates['name'] = newName.trim();
        updates['merchant_name'] = newName.trim();
        mask |= OfflineTransaction.maskMerchant;
      }

      if (updateNotes) {
        final cleanedNotes = (newNotes ?? '').trim();
        updates['notes'] = cleanedNotes.isEmpty ? null : cleanedNotes;
        mask |= OfflineTransaction.maskNotes;
      }

      // Sync accounting flags when switching into/out of special categories.
      if (newCategory.id == LocalCategory.internalTransferCategoryId) {
        updates['is_internal_transfer'] = 1;
        updates['is_refund'] = 0;
        updates['excluded'] = 1;
        updates['kind'] = 'funds_movement';
        updates['refund_ref_id'] = null;
        mask |= OfflineTransaction.maskAccountingFlags;
      } else if (newCategory.id == LocalCategory.refundOffsetCategoryId) {
        updates['is_refund'] = 1;
        updates['is_internal_transfer'] = 0;
        updates['excluded'] = 0;
        updates['kind'] = 'standard';
        updates['nature'] = 'income';
        if (existing.amountCents != null) {
          updates['amount_decimal'] = WechatAmountUtils.formatAmountDecimal(
            cents: existing.amountCents!,
            nature: 'income',
          );
        }
        mask |= OfflineTransaction.maskAccountingFlags;
      } else if (existing.isInternalTransfer || existing.isRefund) {
        // Switching back from transfer/refund to a standard expense/income category.
        final targetNature = newCategory.direction == 'income'
            ? 'income'
            : 'expense';
        updates['is_internal_transfer'] = 0;
        updates['is_refund'] = 0;
        updates['excluded'] = 0;
        updates['kind'] = 'standard';
        updates['nature'] = targetNature;
        updates['refund_ref_id'] = null;
        if (existing.amountCents != null) {
          updates['amount_decimal'] = WechatAmountUtils.formatAmountDecimal(
            cents: existing.amountCents!,
            nature: targetNature,
          );
        }
        mask |= OfflineTransaction.maskAccountingFlags;
      }

      updates['user_modified_mask'] = mask;

      await txn.update(
        'transactions',
        updates,
        where: 'local_id = ?',
        whereArgs: [localId],
      );

      final rawMerchantSample = (newName != null && newName.trim().isNotEmpty)
          ? newName.trim()
          : (existing.merchantName ?? existing.name);
      final normalizedMerchant =
          MerchantNormalizer.normalize(rawMerchantSample);

      // Persist merchant rule only for normal (non-special) categories when requested.
      if (rememberMerchant &&
          normalizedMerchant != null &&
          newCategory.direction != 'special') {
        final ruleDirection = newCategory.direction;
        final updatedRuleRows = await txn.update(
          'merchant_rules',
          {
            'category_id': newCategory.id,
            'raw_merchant_sample': rawMerchantSample,
            'priority': 100,
            'source': 'user',
            'updated_at': nowIso,
          },
          where:
              'normalized_merchant = ? AND direction = ? AND match_type = ? AND is_enabled = 1',
          whereArgs: [normalizedMerchant, ruleDirection, 'exact'],
        );
        if (updatedRuleRows == 0) {
          await txn.insert('merchant_rules', {
            'id': _uuid.v4(),
            'normalized_merchant': normalizedMerchant,
            'raw_merchant_sample': rawMerchantSample,
            'direction': ruleDirection,
            'category_id': newCategory.id,
            'match_type': 'exact',
            'priority': 100,
            'hit_count': 0,
            'last_hit_at': null,
            'source': 'user',
            'is_enabled': 1,
            'created_at': nowIso,
            'updated_at': nowIso,
          });
        }
      }

      final updatedRows = await txn.query(
        'transactions',
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      return OfflineTransaction.fromDatabaseMap(updatedRows.first);
    });
  }

  Future<Map<String, ExistingTransactionSnapshot>> _fetchExistingSnapshots({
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
        where:
            'account_id = ? AND source = ? AND external_id IN ($placeholders)',
        whereArgs: [accountId, 'wechat', ...chunk],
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

  Future<List<LocalCategory>> _loadLocalCategories(
    DatabaseExecutor db, {
    String? direction,
    bool includeArchived = false,
  }) async {
    final whereParts = <String>[];
    final whereArgs = <Object?>[];
    if (!includeArchived) {
      whereParts.add('is_archived = 0');
    }
    if (direction != null) {
      whereParts.add('direction = ?');
      whereArgs.add(direction);
    }

    final rows = await db.query(
      'local_categories',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: whereArgs.isEmpty ? null : whereArgs,
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(LocalCategory.fromDatabaseMap).toList(growable: false);
  }

  Future<List<MerchantRule>> _loadMerchantRules(DatabaseExecutor db) async {
    final rows = await db.query(
      'merchant_rules',
      where: 'is_enabled = 1',
      orderBy: 'priority DESC, updated_at DESC',
    );
    return rows.map(MerchantRule.fromDatabaseMap).toList(growable: false);
  }

  Future<_HistoricalExpenseContext> _loadHistoricalExpensesForRefunds({
    required Database db,
    required String accountId,
    required List<WechatParsedRow> refundRows,
  }) async {
    var minDate = refundRows.first.occurredAt;
    var maxDate = refundRows.first.occurredAt;
    for (final r in refundRows) {
      if (r.occurredAt.isBefore(minDate)) minDate = r.occurredAt;
      if (r.occurredAt.isAfter(maxDate)) maxDate = r.occurredAt;
    }

    final lookbackStart = minDate.subtract(RefundMatcher.maxLookback);
    final rows = await db.query(
      'transactions',
      columns: [
        'local_id',
        'external_id',
        'occurred_at',
        'date',
        'created_at',
        'amount_cents',
        'amount_decimal',
        'amount',
        'merchant_name',
        'name',
        'merchant_order_id',
        'raw_status',
        'category_id',
        'category_name',
        'classify_source',
      ],
      where: 'account_id = ? AND nature = ? AND is_refund = 0 '
          'AND is_internal_transfer = 0 AND COALESCE(excluded, 0) = 0 '
          'AND date >= ? AND date <= ?',
      whereArgs: [
        accountId,
        'expense',
        _formatIsoDate(lookbackStart),
        _formatIsoDate(maxDate),
      ],
      orderBy: 'COALESCE(occurred_at, date || \'T00:00:00\') DESC, created_at DESC',
    );

    if (rows.isEmpty) {
      return const _HistoricalExpenseContext(
        candidates: [],
        remainingRefundableByRefId: {},
      );
    }

    final candidates = <RefundExpenseCandidate>[];
    final refIds = <String>[];

    for (final row in rows) {
      final refId = (row['external_id'] as String?)?.isNotEmpty == true
          ? row['external_id'] as String
          : row['local_id'] as String;
      final amountCents = (row['amount_cents'] as num?)?.toInt() ??
          WechatAmountUtils.parseLegacyBackfillCents(
            (row['amount_decimal'] as String?) ?? (row['amount'] as String?),
          ) ??
          0;
      if (amountCents <= 0) continue;

      final occurredStr =
          (row['occurred_at'] as String?) ?? '${row['date']}T00:00:00';
      final occurredAt = DateTime.tryParse(occurredStr);
      if (occurredAt == null) continue;

      final normalizedMerchant = MerchantNormalizer.normalize(
        (row['merchant_name'] as String?) ?? (row['name'] as String?),
      );

      refIds.add(refId);
      candidates.add(
        RefundExpenseCandidate(
          refId: refId,
          occurredAt: occurredAt,
          createdAtIso: (row['created_at'] as String?) ?? occurredStr,
          amountCents: amountCents,
          normalizedMerchant: normalizedMerchant,
          merchantOrderId: row['merchant_order_id'] as String?,
          rawStatus: row['raw_status'] as String?,
          categoryId: row['category_id'] as String?,
          categoryName: row['category_name'] as String?,
          classifySource: row['classify_source'] as String?,
        ),
      );
    }

    final alreadyLinkedSums = await _queryAlreadyRefundedSums(
      db: db,
      accountId: accountId,
      refIds: refIds,
    );
    final remaining = <String, int>{
      for (final c in candidates)
        c.refId: math.max(0, c.amountCents - (alreadyLinkedSums[c.refId] ?? 0)),
    };

    return _HistoricalExpenseContext(
      candidates: candidates,
      remainingRefundableByRefId: remaining,
    );
  }

  Future<Map<String, int>> _queryAlreadyRefundedSums({
    required DatabaseExecutor db,
    required String accountId,
    required List<String> refIds,
  }) async {
    if (refIds.isEmpty) return const {};
    const chunkSize = 400;
    final sums = <String, int>{};

    for (var i = 0; i < refIds.length; i += chunkSize) {
      final chunk = refIds.sublist(i, math.min(i + chunkSize, refIds.length));
      final placeholders = List.filled(chunk.length, '?').join(', ');
      final rows = await db.rawQuery(
        '''
        SELECT refund_ref_id, COALESCE(SUM(amount_cents), 0) AS refunded_cents
        FROM transactions
        WHERE account_id = ?
          AND is_refund = 1
          AND refund_ref_id IN ($placeholders)
        GROUP BY refund_ref_id
        ''',
        [accountId, ...chunk],
      );
      for (final row in rows) {
        final refId = row['refund_ref_id'] as String?;
        if (refId == null) continue;
        sums[refId] = (row['refunded_cents'] as num?)?.toInt() ?? 0;
      }
    }

    return sums;
  }

  Future<bool> _upgradeAlignedNotifyInTxn({
    required Transaction txn,
    required String notifyLocalId,
    required WechatPreviewItem item,
    required String importBatchId,
    required String nowIso,
  }) async {
    final row = item.parsedRow;
    if (row == null) return false;

    final existingRows = await txn.query(
      'transactions',
      where: "local_id = ? AND source = 'wechat_notify'",
      whereArgs: [notifyLocalId],
      limit: 1,
    );
    if (existingRows.isEmpty) return false;

    // Ensure the official external_id is not already present (idempotency guard).
    final existingOfficial = await txn.query(
      'transactions',
      columns: ['local_id'],
      where: 'account_id = ? AND source = ? AND external_id = ?',
      whereArgs: [existingRows.first['account_id'], 'wechat', row.externalId],
      limit: 1,
    );
    if (existingOfficial.isNotEmpty) return false;

    final mask = (existingRows.first['user_modified_mask'] as num?)?.toInt() ?? 0;
    final updates = <String, Object?>{
      'source': 'wechat',
      'external_id': row.externalId,
      'merchant_order_id': row.merchantOrderId,
      'payment_method': row.paymentMethod,
      'raw_type': row.rawType,
      'raw_status': row.rawStatus,
      'product_desc': row.productDesc,
      'occurred_at': row.occurredAtIso,
      'date': row.date,
      'import_batch_id': importBatchId,
      'refund_ref_id': item.refundRefId,
      'updated_at': nowIso,
    };

    if ((mask & OfflineTransaction.maskCategory) == 0) {
      updates['category_id'] = item.categoryId;
      updates['category_name'] = item.categoryName;
      updates['classify_source'] = item.classifySource ?? 'unclassified';
    }
    if ((mask & OfflineTransaction.maskMerchant) == 0) {
      updates['name'] = row.displayName;
      updates['merchant_name'] = row.rawCounterparty;
    }
    if ((mask & OfflineTransaction.maskNotes) == 0 && row.notes != null) {
      updates['notes'] = row.notes;
    }
    if ((mask & OfflineTransaction.maskAccountingFlags) == 0) {
      updates['nature'] = row.nature;
      updates['kind'] = row.kind;
      updates['excluded'] = row.excluded ? 1 : 0;
      updates['is_refund'] = row.isRefund ? 1 : 0;
      updates['is_internal_transfer'] = row.isInternalTransfer ? 1 : 0;
      updates['amount_decimal'] = row.amountDecimal;
    }

    final changed = await txn.update(
      'transactions',
      updates,
      where: 'local_id = ?',
      whereArgs: [notifyLocalId],
    );
    return changed > 0;
  }

  Future<List<_UnalignedNotifyCandidate>> _loadWechatNotifyCandidates({
    required Database db,
    required String accountId,
    required List<WechatParsedRow> rows,
  }) async {
    if (rows.isEmpty) return const [];
    var minTime = rows.first.occurredAt;
    var maxTime = rows.first.occurredAt;
    for (final r in rows) {
      if (r.occurredAt.isBefore(minTime)) minTime = r.occurredAt;
      if (r.occurredAt.isAfter(maxTime)) maxTime = r.occurredAt;
    }
    const window = Duration(minutes: 10);
    final queryRows = await db.query(
      'transactions',
      columns: [
        'local_id',
        'occurred_at',
        'date',
        'amount_cents',
        'nature',
        'is_refund',
        'category_id',
        'category_name',
        'user_modified_mask',
      ],
      where: "account_id = ? AND source = 'wechat_notify' "
          "AND COALESCE(occurred_at, date || 'T00:00:00') >= ? "
          "AND COALESCE(occurred_at, date || 'T00:00:00') <= ?",
      whereArgs: [
        accountId,
        _formatIsoDateTime(minTime.subtract(window)),
        _formatIsoDateTime(maxTime.add(window)),
      ],
    );

    final result = <_UnalignedNotifyCandidate>[];
    for (final r in queryRows) {
      final occurredStr =
          (r['occurred_at'] as String?) ?? '${r['date']}T00:00:00';
      final dt = DateTime.tryParse(occurredStr);
      final cents = (r['amount_cents'] as num?)?.toInt() ?? 0;
      if (dt == null || cents <= 0) continue;
      result.add(
        _UnalignedNotifyCandidate(
          localId: r['local_id'] as String,
          occurredAt: dt,
          amountCents: cents,
          nature: r['nature'] as String,
          isRefund: ((r['is_refund'] as num?)?.toInt() ?? 0) != 0,
          categoryId: r['category_id'] as String?,
          categoryName: r['category_name'] as String?,
          userModifiedMask: (r['user_modified_mask'] as num?)?.toInt() ?? 0,
        ),
      );
    }
    return result;
  }

  _UnalignedNotifyCandidate? _matchUnalignedNotify({
    required WechatParsedRow row,
    required List<_UnalignedNotifyCandidate> candidates,
    required Set<String> claimedIds,
  }) {
    const maxDelta = Duration(minutes: 10);
    _UnalignedNotifyCandidate? best;
    Duration? bestDiff;
    for (final c in candidates) {
      if (claimedIds.contains(c.localId)) continue;
      if (c.amountCents != row.amountCents) continue;
      if (c.nature != row.nature || c.isRefund != row.isRefund) continue;
      final diff = row.occurredAt.difference(c.occurredAt).abs();
      if (diff > maxDelta) continue;
      if (bestDiff == null || diff < bestDiff) {
        best = c;
        bestDiff = diff;
      }
    }
    return best;
  }

  /// Step 2.6: Reverse cross-channel reconciliation for bank-first -> WeChat-second
  /// import order. Marks matching unreconciled `source='bank'` rows as excluded
  /// duplicates pointing to the primary WeChat transaction.
  Future<void> _reconcileExistingBankRowsInTxn({
    required Transaction txn,
    required List<_CommittedExpenseRef> insertedExpenses,
    required String nowIso,
  }) async {
    var minTime = insertedExpenses.first.occurredAt;
    var maxTime = insertedExpenses.first.occurredAt;
    for (final exp in insertedExpenses) {
      if (exp.occurredAt.isBefore(minTime)) minTime = exp.occurredAt;
      if (exp.occurredAt.isAfter(maxTime)) maxTime = exp.occurredAt;
    }

    final startDate = _formatIsoDate(minTime.subtract(const Duration(days: 1)));
    final endDate = _formatIsoDate(maxTime.add(const Duration(days: 1)));

    final accountRows = await txn.query('accounts', columns: ['id', 'name']);
    final accountNames = <String, String>{
      for (final a in accountRows) a['id'] as String: a['name'] as String,
    };

    final bankRows = await txn.query(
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
        'user_modified_mask',
      ],
      where: "source = 'bank' AND nature = 'expense' AND is_refund = 0 "
          "AND is_internal_transfer = 0 AND COALESCE(excluded, 0) = 0 "
          "AND reconciled_ref_id IS NULL "
          "AND date >= ? AND date <= ?",
      whereArgs: [startDate, endDate],
    );
    if (bankRows.isEmpty) return;

    final bankCandidates = <CrossChannelExpenseRef>[];
    for (final r in bankRows) {
      final cents = (r['amount_cents'] as num?)?.toInt() ?? 0;
      if (cents <= 0) continue;
      final dt = DateTime.tryParse(
        (r['occurred_at'] as String?) ?? '${r['date']}T00:00:00',
      );
      if (dt == null) continue;
      final acctId = r['account_id'] as String;
      bankCandidates.add(
        CrossChannelExpenseRef(
          localId: r['local_id'] as String,
          externalId: (r['external_id'] as String?) ?? '',
          accountId: acctId,
          accountName: accountNames[acctId] ?? (r['payment_method'] as String?),
          occurredAt: dt,
          date: r['date'] as String,
          amountCents: cents,
          paymentMethod: r['payment_method'] as String?,
          counterparty: (r['merchant_name'] as String?) ?? (r['name'] as String?),
          productDesc: r['product_desc'] as String?,
          rawType: r['raw_type'] as String?,
          notes: r['notes'] as String?,
          userModifiedMask: (r['user_modified_mask'] as num?)?.toInt() ?? 0,
        ),
      );
    }

    final claimedBankLocalIds = <String>{};
    for (final exp in insertedExpenses) {
      final wechatRef = CrossChannelExpenseRef(
        localId: '',
        externalId: exp.refId,
        accountId: DatabaseHelper.defaultWechatAccountId,
        occurredAt: exp.occurredAt,
        date: _formatIsoDate(exp.occurredAt),
        amountCents: exp.amountCents,
        paymentMethod: exp.paymentMethod,
        counterparty: exp.normalizedMerchant,
      );
      final matchedBank = CrossChannelReconciler.matchBankForWechatExpense(
        wechatExpense: wechatRef,
        bankCandidates: bankCandidates,
        claimedBankLocalIds: claimedBankLocalIds,
      );
      if (matchedBank == null) continue;
      claimedBankLocalIds.add(matchedBank.localId);

      await txn.update(
        'transactions',
        {
          'excluded': 1,
          'kind': 'reconciled_duplicate',
          'reconciled_ref_id': exp.refId,
          'reconciled_reason': CrossChannelReconciler.defaultReason,
          'updated_at': nowIso,
        },
        where: 'local_id = ?',
        whereArgs: [matchedBank.localId],
      );
    }
  }

  static String _formatIsoDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}'
        'T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  static String _formatIsoDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}';
  }
}

class _HistoricalExpenseContext {
  final List<RefundExpenseCandidate> candidates;
  final Map<String, int> remainingRefundableByRefId;

  const _HistoricalExpenseContext({
    required this.candidates,
    required this.remainingRefundableByRefId,
  });
}

class _UnalignedNotifyCandidate {
  final String localId;
  final DateTime occurredAt;
  final int amountCents;
  final String nature;
  final bool isRefund;
  final String? categoryId;
  final String? categoryName;
  final int userModifiedMask;

  const _UnalignedNotifyCandidate({
    required this.localId,
    required this.occurredAt,
    required this.amountCents,
    required this.nature,
    required this.isRefund,
    this.categoryId,
    this.categoryName,
    required this.userModifiedMask,
  });
}
