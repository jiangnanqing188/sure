class ImportBatch {
  final String id;
  final String source;
  final String accountId;
  final String fileName;
  final String fileType;
  final String? fileEncoding;
  final String? fileSha256;
  final String? periodStart;
  final String? periodEnd;
  final String currency;
  final int totalRows;
  final int insertedCount;
  final int skippedDuplicateCount;
  final int skippedZeroCount;
  final int refundCount;
  final int transferCount;
  final int errorCount;
  final int grossExpenseCents;
  final int refundOffsetCents;
  final int netExpenseCents;
  final int excessRefundCents;
  final int totalIncomeCents;
  final String status; // 'active', 'reverted', 'failed'
  final DateTime? revertedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ImportBatch({
    required this.id,
    required this.source,
    required this.accountId,
    required this.fileName,
    required this.fileType,
    this.fileEncoding,
    this.fileSha256,
    this.periodStart,
    this.periodEnd,
    this.currency = 'CNY',
    this.totalRows = 0,
    this.insertedCount = 0,
    this.skippedDuplicateCount = 0,
    this.skippedZeroCount = 0,
    this.refundCount = 0,
    this.transferCount = 0,
    this.errorCount = 0,
    this.grossExpenseCents = 0,
    this.refundOffsetCents = 0,
    this.netExpenseCents = 0,
    this.excessRefundCents = 0,
    this.totalIncomeCents = 0,
    this.status = 'active',
    this.revertedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isActive => status == 'active';
  bool get isReverted => status == 'reverted';

  factory ImportBatch.fromDatabaseMap(Map<String, dynamic> map) {
    return ImportBatch(
      id: map['id'] as String,
      source: map['source'] as String,
      accountId: map['account_id'] as String,
      fileName: map['file_name'] as String,
      fileType: map['file_type'] as String,
      fileEncoding: map['file_encoding'] as String?,
      fileSha256: map['file_sha256'] as String?,
      periodStart: map['period_start'] as String?,
      periodEnd: map['period_end'] as String?,
      currency: (map['currency'] as String?) ?? 'CNY',
      totalRows: (map['total_rows'] as num?)?.toInt() ?? 0,
      insertedCount: (map['inserted_count'] as num?)?.toInt() ?? 0,
      skippedDuplicateCount:
          (map['skipped_duplicate_count'] as num?)?.toInt() ?? 0,
      skippedZeroCount: (map['skipped_zero_count'] as num?)?.toInt() ?? 0,
      refundCount: (map['refund_count'] as num?)?.toInt() ?? 0,
      transferCount: (map['transfer_count'] as num?)?.toInt() ?? 0,
      errorCount: (map['error_count'] as num?)?.toInt() ?? 0,
      grossExpenseCents: (map['gross_expense_cents'] as num?)?.toInt() ?? 0,
      refundOffsetCents: (map['refund_offset_cents'] as num?)?.toInt() ?? 0,
      netExpenseCents: (map['net_expense_cents'] as num?)?.toInt() ?? 0,
      excessRefundCents: (map['excess_refund_cents'] as num?)?.toInt() ?? 0,
      totalIncomeCents: (map['total_income_cents'] as num?)?.toInt() ?? 0,
      status: (map['status'] as String?) ?? 'active',
      revertedAt: map['reverted_at'] != null
          ? DateTime.parse(map['reverted_at'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class ImportCommitResult {
  final String batchId;
  final int insertedCount;
  final int skippedCount;
  final int refundCount;
  final int transferCount;
  final int grossExpenseCents;
  final int refundOffsetCents;
  final int netExpenseCents;
  final int excessRefundCents;
  final int totalIncomeCents;

  const ImportCommitResult({
    required this.batchId,
    required this.insertedCount,
    required this.skippedCount,
    this.refundCount = 0,
    this.transferCount = 0,
    this.grossExpenseCents = 0,
    this.refundOffsetCents = 0,
    this.netExpenseCents = 0,
    this.excessRefundCents = 0,
    this.totalIncomeCents = 0,
  });
}

class RevertBatchResult {
  final String batchId;
  final int deletedCount;
  final bool alreadyReverted;

  const RevertBatchResult({
    required this.batchId,
    required this.deletedCount,
    required this.alreadyReverted,
  });
}
