import 'dart:math' as math;

import '../utils/wechat_amount_utils.dart';

enum WechatParseErrorCode {
  emptyFile,
  fileTooLarge,
  legacyXlsNotSupported,
  encryptedFileNotSupported,
  headerNotFound,
  unsupportedEncoding,
  invalidXlsx,
}

class WechatParseException implements Exception {
  final WechatParseErrorCode code;
  final String message;

  const WechatParseException(this.code, this.message);

  @override
  String toString() => 'WechatParseException($code): $message';
}

enum PreviewItemStatus {
  newRecord,
  newRefund,
  skippedDuplicate,
  skippedZero,
  skippedInTransit,
  error,
}

class WechatParsedRow {
  final int rowNumber;
  final String rawLineSummary;
  final DateTime occurredAt;
  final String occurredAtIso;
  final String date;
  final String? rawType;
  final String? rawCounterparty;
  final String? normalizedMerchant;
  final String displayName;
  final String? productDesc;
  final String rawDirection;
  final int amountCents;
  final String amountDisplay;
  final String amountDecimal;
  final String? paymentMethod;
  final String? rawStatus;
  final String externalId;
  final String? merchantOrderId;
  final String? notes;
  final String nature;
  final String kind;
  final bool excluded;
  final bool isRefund;
  final bool isInternalTransfer;

  const WechatParsedRow({
    required this.rowNumber,
    required this.rawLineSummary,
    required this.occurredAt,
    required this.occurredAtIso,
    required this.date,
    this.rawType,
    this.rawCounterparty,
    this.normalizedMerchant,
    required this.displayName,
    this.productDesc,
    required this.rawDirection,
    required this.amountCents,
    required this.amountDisplay,
    required this.amountDecimal,
    this.paymentMethod,
    this.rawStatus,
    required this.externalId,
    this.merchantOrderId,
    this.notes,
    required this.nature,
    required this.kind,
    required this.excluded,
    required this.isRefund,
    required this.isInternalTransfer,
  });
}

class ExistingTransactionSnapshot {
  final String localId;
  final String externalId;
  final String? categoryId;
  final String? categoryName;
  final String? merchantName;
  final String? notes;
  final int userModifiedMask;

  const ExistingTransactionSnapshot({
    required this.localId,
    required this.externalId,
    this.categoryId,
    this.categoryName,
    this.merchantName,
    this.notes,
    required this.userModifiedMask,
  });

  bool get isProtected => (userModifiedMask & 0x0F) != 0;
}

class WechatPreviewItem {
  final PreviewItemStatus status;
  final int rowNumber;
  final WechatParsedRow? parsedRow;
  final String rawSummary;
  final String reason;
  final String? reimportGuidance;
  final String? categoryId;
  final String? categoryName;
  final String? classifySource;
  final String? matchedRuleId;
  final String? refundRefId;
  final ExistingTransactionSnapshot? existingSnapshot;

  /// When non-null, committing this formal bill row upgrades an existing
  /// `wechat_notify` or `bank_notify` transaction in place (filling official
  /// `external_id` and metadata while preserving any `user_modified_mask` edits).
  final String? alignedNotifyLocalId;

  /// Source channel for this item (`'wechat'` or `'bank'`).
  final String source;

  /// When non-null, this bank expense was cross-channel reconciled against a
  /// WeChat card-bound expense and is stored with `excluded = 1` so total
  /// spending is only counted once.
  final String? reconciledRefId;
  final String? reconciledReason;

  const WechatPreviewItem({
    required this.status,
    required this.rowNumber,
    this.parsedRow,
    required this.rawSummary,
    required this.reason,
    this.reimportGuidance,
    this.categoryId,
    this.categoryName,
    this.classifySource,
    this.matchedRuleId,
    this.refundRefId,
    this.existingSnapshot,
    this.alignedNotifyLocalId,
    this.source = 'wechat',
    this.reconciledRefId,
    this.reconciledReason,
  });

  bool get isCommittable =>
      status == PreviewItemStatus.newRecord ||
      status == PreviewItemStatus.newRefund;

  bool get isAlignedNotificationUpgrade => alignedNotifyLocalId != null;
  bool get isReconciledDuplicate =>
      reconciledRefId != null && reconciledRefId!.isNotEmpty;

  bool get isProtectedByUserMask => existingSnapshot?.isProtected ?? false;
  String? get protectedCategoryName => existingSnapshot?.categoryName;

  int get amountCents => parsedRow?.amountCents ?? 0;
  String get nature => parsedRow?.nature ?? 'expense';
  bool get isRefund => parsedRow?.isRefund ?? false;
  bool get isInternalTransfer => parsedRow?.isInternalTransfer ?? false;
  String? get externalId => parsedRow?.externalId;

  Map<String, dynamic> toTransactionDbMap({
    required String localId,
    required String accountId,
    required String importBatchId,
    required String nowIso,
    String currency = 'CNY',
  }) {
    final row = parsedRow!;
    return {
      'local_id': localId,
      'server_id': null,
      'account_id': accountId,
      'name': row.displayName,
      'date': row.date,
      'amount': row.amountDisplay,
      'currency': currency,
      'nature': row.nature,
      'notes': row.notes,
      'category_id': categoryId,
      'category_name': categoryName,
      'merchant_id': null,
      'merchant_name': row.rawCounterparty,
      'tag_ids': '[]',
      'tag_names': '[]',
      'amount_decimal': row.amountDecimal,
      'kind': isReconciledDuplicate ? 'reconciled_duplicate' : row.kind,
      'excluded': (row.excluded || isReconciledDuplicate) ? 1 : 0,
      'split_parent': 0,
      'sync_status': 'local_only',
      'created_at': nowIso,
      'updated_at': nowIso,
      'occurred_at': row.occurredAtIso,
      'amount_cents': row.amountCents,
      'source': source,
      'external_id': row.externalId,
      'merchant_order_id': row.merchantOrderId,
      'payment_method': row.paymentMethod,
      'raw_type': row.rawType,
      'raw_status': row.rawStatus,
      'product_desc': row.productDesc,
      'import_batch_id': importBatchId,
      'user_modified_mask': 0,
      'classify_source': classifySource ?? 'unclassified',
      'is_refund': row.isRefund ? 1 : 0,
      'refund_ref_id': refundRefId,
      'is_internal_transfer': row.isInternalTransfer ? 1 : 0,
      'reconciled_ref_id': reconciledRefId,
      'reconciled_reason': reconciledReason,
    };
  }
}

class WechatParseResult {
  final String fileName;
  final String fileType; // 'csv' or 'xlsx'
  final String fileEncoding;
  final String fileSha256;
  final String currency;
  final int totalRows;
  final List<WechatParsedRow> rows;
  final List<WechatParsedRow> zeroRows;
  final List<WechatPreviewItem> skippedInTransitItems;
  final List<WechatPreviewItem> errorItems;

  const WechatParseResult({
    required this.fileName,
    required this.fileType,
    required this.fileEncoding,
    required this.fileSha256,
    this.currency = 'CNY',
    required this.totalRows,
    required this.rows,
    required this.zeroRows,
    required this.skippedInTransitItems,
    required this.errorItems,
  });
}

class WechatImportPreview {
  final String accountId;
  final String? accountName;
  final String source;
  final String fileName;
  final String fileType;
  final String fileEncoding;
  final String fileSha256;
  final String currency;
  final int totalRows;
  final String? periodStart;
  final String? periodEnd;
  final bool hasActiveDuplicateFileWarning;
  final String? duplicateFileBatchName;
  final String? duplicateFileImportedAt;
  final List<WechatPreviewItem> newRecordItems;
  final List<WechatPreviewItem> newRefundItems;
  final List<WechatPreviewItem> skippedDuplicateItems;
  final List<WechatPreviewItem> skippedZeroItems;
  final List<WechatPreviewItem> skippedInTransitItems;
  final List<WechatPreviewItem> errorItems;

  const WechatImportPreview({
    required this.accountId,
    this.accountName,
    this.source = 'wechat',
    required this.fileName,
    required this.fileType,
    required this.fileEncoding,
    required this.fileSha256,
    required this.currency,
    required this.totalRows,
    this.periodStart,
    this.periodEnd,
    this.hasActiveDuplicateFileWarning = false,
    this.duplicateFileBatchName,
    this.duplicateFileImportedAt,
    required this.newRecordItems,
    required this.newRefundItems,
    required this.skippedDuplicateItems,
    required this.skippedZeroItems,
    required this.skippedInTransitItems,
    required this.errorItems,
  });

  List<WechatPreviewItem> get commitItems => [
        ...newRecordItems,
        ...newRefundItems,
      ];

  /// Combined list for the UI "跳过/忽略 (N)" tab (duplicates + zero-amount + in-transit).
  List<WechatPreviewItem> get skippedOrIgnoredItems => [
        ...skippedDuplicateItems,
        ...skippedZeroItems,
        ...skippedInTransitItems,
      ];

  int get newCount => newRecordItems.length;
  int get refundCount => newRefundItems.length;
  int get skippedDuplicateCount => skippedDuplicateItems.length;
  int get skippedZeroCount => skippedZeroItems.length;
  int get skippedInTransitCount => skippedInTransitItems.length;
  int get skippedOrIgnoredCount =>
      skippedDuplicateCount + skippedZeroCount + skippedInTransitCount;
  int get errorCount => errorItems.length;
  int get commitCount => newRecordItems.length + newRefundItems.length;

  int get internalTransferCount =>
      newRecordItems.where((item) => item.isInternalTransfer).length;

  int get reconciledDuplicateCount =>
      newRecordItems.where((item) => item.isReconciledDuplicate).length;

  int get grossExpenseCents => newRecordItems
      .where(
        (item) =>
            item.nature == 'expense' &&
            !item.isInternalTransfer &&
            !item.isReconciledDuplicate,
      )
      .fold(0, (sum, item) => sum + item.amountCents);

  int get refundOffsetCents =>
      newRefundItems.fold(0, (sum, item) => sum + item.amountCents);

  int get netExpenseCents => math.max(0, grossExpenseCents - refundOffsetCents);

  int get excessRefundCents =>
      math.max(0, refundOffsetCents - grossExpenseCents);

  int get totalIncomeCents => newRecordItems
      .where((item) => item.nature == 'income' && !item.isInternalTransfer)
      .fold(0, (sum, item) => sum + item.amountCents);

  int get netSavingsCents =>
      totalIncomeCents + refundOffsetCents - grossExpenseCents;

  String get formattedNetExpense =>
      WechatAmountUtils.formatCentsCurrency(netExpenseCents);
  String get formattedTotalIncome =>
      WechatAmountUtils.formatCentsCurrency(totalIncomeCents);
  String get formattedExcessRefund =>
      WechatAmountUtils.formatCentsCurrency(excessRefundCents);
}
