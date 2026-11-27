import 'dart:convert';

import 'transaction.dart';

enum SyncStatus {
  synced, // Transaction is synced with server
  pending, // Transaction is waiting to be synced (create)
  failed, // Last sync attempt failed
  pendingDelete, // Transaction is waiting to be deleted on server
  localOnly, // Local-only record (not queued for server upload/cache purge)
}

class OfflineTransaction extends Transaction {
  /// Bitmask constants for [userModifiedMask] protecting local user edits.
  static const int maskCategory = 0x01;
  static const int maskMerchant = 0x02;
  static const int maskNotes = 0x04;
  static const int maskAccountingFlags = 0x08;
  static const int maskAll = 0x0F;

  final String localId;
  final SyncStatus syncStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  // v5 Module 1 local-ledger & WeChat import metadata
  final String? occurredAt;
  final int? amountCents;
  final String? source;
  final String? externalId;
  final String? merchantOrderId;
  final String? paymentMethod;
  final String? rawType;
  final String? rawStatus;
  final String? productDesc;
  final String? importBatchId;
  final int userModifiedMask;
  final String? classifySource;
  final bool isRefund;
  final String? refundRefId;
  final bool isInternalTransfer;
  final String? reconciledRefId;
  final String? reconciledReason;

  OfflineTransaction({
    super.id,
    required this.localId,
    required super.accountId,
    required super.name,
    required super.date,
    required super.amount,
    required super.currency,
    required super.nature,
    super.notes,
    super.categoryId,
    super.categoryName,
    super.categoryProvided = true,
    super.merchantId,
    super.merchantName,
    super.merchantProvided = true,
    super.tagIds,
    super.tagNames,
    super.tagsProvided = true,
    super.amountDecimal,
    super.kind,
    super.excluded,
    super.splitParent,
    this.syncStatus = SyncStatus.pending,
    DateTime? createdAt,
    DateTime? updatedAt,
    this.occurredAt,
    this.amountCents,
    this.source,
    this.externalId,
    this.merchantOrderId,
    this.paymentMethod,
    this.rawType,
    this.rawStatus,
    this.productDesc,
    this.importBatchId,
    this.userModifiedMask = 0,
    this.classifySource,
    this.isRefund = false,
    this.refundRefId,
    this.isInternalTransfer = false,
    this.reconciledRefId,
    this.reconciledReason,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  bool get isReconciledDuplicate =>
      reconciledRefId != null && reconciledRefId!.isNotEmpty;

  bool get hasAnyUserModification => (userModifiedMask & maskAll) != 0;
  bool get isCategoryLocked => (userModifiedMask & maskCategory) != 0;
  bool get isMerchantLocked => (userModifiedMask & maskMerchant) != 0;
  bool get isNotesLocked => (userModifiedMask & maskNotes) != 0;
  bool get isAccountingFlagsLocked =>
      (userModifiedMask & maskAccountingFlags) != 0;

  bool get isSynced => syncStatus == SyncStatus.synced && id != null;
  bool get isPending => syncStatus == SyncStatus.pending;
  bool get hasFailed => syncStatus == SyncStatus.failed;
  bool get isLocalOnly => syncStatus == SyncStatus.localOnly;

  factory OfflineTransaction.fromTransaction(
    Transaction transaction, {
    required String localId,
    SyncStatus syncStatus = SyncStatus.synced,
  }) {
    return OfflineTransaction(
      id: transaction.id,
      localId: localId,
      accountId: transaction.accountId,
      name: transaction.name,
      date: transaction.date,
      amount: transaction.amount,
      currency: transaction.currency,
      nature: transaction.nature,
      notes: transaction.notes,
      categoryId: transaction.categoryId,
      categoryName: transaction.categoryName,
      categoryProvided: transaction.categoryProvided,
      merchantId: transaction.merchantId,
      merchantName: transaction.merchantName,
      merchantProvided: transaction.merchantProvided,
      tagIds: transaction.tagIds,
      tagNames: transaction.tagNames,
      tagsProvided: transaction.tagsProvided,
      amountDecimal: transaction.amountDecimal,
      kind: transaction.kind,
      excluded: transaction.excluded,
      splitParent: transaction.splitParent,
      syncStatus: syncStatus,
    );
  }

  factory OfflineTransaction.fromDatabaseMap(Map<String, dynamic> map) {
    final tagIds = _decodeStringList(map['tag_ids'] as String?);
    final tagNames = _decodeStringList(map['tag_names'] as String?);
    final tagsProvided =
        map.containsKey('tag_ids') || map.containsKey('tag_names');

    return OfflineTransaction(
      id: map['server_id'] as String?,
      localId: map['local_id'] as String,
      accountId: map['account_id'] as String,
      name: map['name'] as String,
      date: map['date'] as String,
      amount: map['amount'] as String,
      currency: map['currency'] as String,
      nature: map['nature'] as String,
      notes: map['notes'] as String?,
      categoryId: map['category_id'] as String?,
      categoryName: map['category_name'] as String?,
      merchantId: map['merchant_id'] as String?,
      merchantName: map['merchant_name'] as String?,
      tagIds: tagIds,
      tagNames: tagNames,
      tagsProvided: tagsProvided,
      amountDecimal: map['amount_decimal'] as String?,
      kind: map['kind'] as String?,
      excluded: _decodeBool(map['excluded']),
      splitParent: _decodeBool(map['split_parent']),
      syncStatus: _parseSyncStatus(map['sync_status'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
      occurredAt: map['occurred_at'] as String?,
      amountCents: _parseInt(map['amount_cents']),
      source: map['source'] as String?,
      externalId: map['external_id'] as String?,
      merchantOrderId: map['merchant_order_id'] as String?,
      paymentMethod: map['payment_method'] as String?,
      rawType: map['raw_type'] as String?,
      rawStatus: map['raw_status'] as String?,
      productDesc: map['product_desc'] as String?,
      importBatchId: map['import_batch_id'] as String?,
      userModifiedMask: _parseInt(map['user_modified_mask']) ?? 0,
      classifySource: map['classify_source'] as String?,
      isRefund: _decodeBool(map['is_refund']) ?? false,
      refundRefId: map['refund_ref_id'] as String?,
      isInternalTransfer: _decodeBool(map['is_internal_transfer']) ?? false,
      reconciledRefId: map['reconciled_ref_id'] as String?,
      reconciledReason: map['reconciled_reason'] as String?,
    );
  }

  Map<String, dynamic> toDatabaseMap() {
    return {
      'local_id': localId,
      'server_id': id,
      'account_id': accountId,
      'name': name,
      'date': date,
      'amount': amount,
      'currency': currency,
      'nature': nature,
      'notes': notes,
      'category_id': categoryId,
      'category_name': categoryName,
      'merchant_id': merchantId,
      'merchant_name': merchantName,
      'tag_ids': jsonEncode(tagIds),
      'tag_names': jsonEncode(tagNames),
      'amount_decimal': amountDecimal,
      'kind': kind,
      'excluded': _encodeBool(excluded),
      'split_parent': _encodeBool(splitParent),
      'sync_status': _syncStatusToString(syncStatus),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'occurred_at': occurredAt,
      'amount_cents': amountCents,
      'source': source,
      'external_id': externalId,
      'merchant_order_id': merchantOrderId,
      'payment_method': paymentMethod,
      'raw_type': rawType,
      'raw_status': rawStatus,
      'product_desc': productDesc,
      'import_batch_id': importBatchId,
      'user_modified_mask': userModifiedMask,
      'classify_source': classifySource,
      'is_refund': isRefund ? 1 : 0,
      'refund_ref_id': refundRefId,
      'is_internal_transfer': isInternalTransfer ? 1 : 0,
      'reconciled_ref_id': reconciledRefId,
      'reconciled_reason': reconciledReason,
    };
  }

  Transaction toTransaction() {
    return Transaction(
      id: id,
      accountId: accountId,
      name: name,
      date: date,
      amount: amount,
      currency: currency,
      nature: nature,
      notes: notes,
      categoryId: categoryId,
      categoryName: categoryName,
      categoryProvided: categoryProvided,
      merchantId: merchantId,
      merchantName: merchantName,
      merchantProvided: merchantProvided,
      tagIds: tagIds,
      tagNames: tagNames,
      tagsProvided: tagsProvided,
      amountDecimal: amountDecimal,
      kind: kind,
      excluded: excluded,
      splitParent: splitParent,
    );
  }

  Transaction toTransactionWithSubmittedUpdate({
    String? name,
    String? notes,
    String? categoryId,
    String? merchantId,
    List<String>? tagIds,
  }) {
    final nextTagIds = tagIds ?? this.tagIds;
    final tagNamesById = <String, String>{};
    for (var i = 0; i < this.tagIds.length; i++) {
      tagNamesById[this.tagIds[i]] = i < tagNames.length ? tagNames[i] : '';
    }

    final nextCategoryId = categoryId ?? this.categoryId;
    final nextMerchantId = merchantId ?? this.merchantId;

    return Transaction(
      id: id,
      accountId: accountId,
      name: name ?? this.name,
      date: date,
      amount: amount,
      currency: currency,
      nature: nature,
      notes: notes ?? this.notes,
      categoryId: nextCategoryId,
      categoryName: nextCategoryId == this.categoryId ? categoryName : null,
      categoryProvided: true,
      merchantId: nextMerchantId,
      merchantName: nextMerchantId == this.merchantId ? merchantName : null,
      merchantProvided: true,
      tagIds: nextTagIds,
      tagNames: nextTagIds.map((tagId) => tagNamesById[tagId] ?? '').toList(),
      tagsProvided: true,
      amountDecimal: amountDecimal,
      kind: kind,
      excluded: excluded,
      splitParent: splitParent,
    );
  }

  OfflineTransaction mergeServerTransaction(
    Transaction transaction, {
    required String accountId,
  }) {
    final nextCategoryId = isCategoryLocked
        ? categoryId
        : (transaction.categoryProvided ? transaction.categoryId : categoryId);
    final nextCategoryName = isCategoryLocked
        ? categoryName
        : (transaction.categoryProvided
            ? transaction.categoryName
            : categoryName);
    final nextName = isMerchantLocked ? name : transaction.name;
    final nextMerchantId = isMerchantLocked
        ? merchantId
        : (transaction.merchantProvided ? transaction.merchantId : merchantId);
    final nextMerchantName = isMerchantLocked
        ? merchantName
        : (transaction.merchantProvided
            ? transaction.merchantName
            : merchantName);
    final nextNotes = isNotesLocked ? notes : transaction.notes;
    final nextNature = isAccountingFlagsLocked ? nature : transaction.nature;
    final nextKind =
        isAccountingFlagsLocked ? kind : (transaction.kind ?? kind);
    final nextExcluded =
        isAccountingFlagsLocked ? excluded : (transaction.excluded ?? excluded);

    return OfflineTransaction(
      id: transaction.id,
      localId: localId,
      accountId: accountId,
      name: nextName,
      date: transaction.date,
      amount: transaction.amount,
      currency: transaction.currency,
      nature: nextNature,
      notes: nextNotes,
      categoryId: nextCategoryId,
      categoryName: nextCategoryName,
      merchantId: nextMerchantId,
      merchantName: nextMerchantName,
      tagIds: transaction.tagsProvided ? transaction.tagIds : tagIds,
      tagNames: transaction.tagsProvided ? transaction.tagNames : tagNames,
      // An older server leaves these out; the cached value came from the same
      // server, so it is null too unless the amount is unchanged.
      amountDecimal: transaction.amountDecimal ??
          (transaction.amount == amount ? amountDecimal : null),
      kind: nextKind,
      excluded: nextExcluded,
      splitParent: transaction.splitParent ?? splitParent,
      syncStatus: SyncStatus.synced,
      createdAt: createdAt,
      updatedAt: DateTime.now(),
      occurredAt: occurredAt,
      amountCents: amountCents,
      source: source,
      externalId: externalId,
      merchantOrderId: merchantOrderId,
      paymentMethod: paymentMethod,
      rawType: rawType,
      rawStatus: rawStatus,
      productDesc: productDesc,
      importBatchId: importBatchId,
      userModifiedMask: userModifiedMask,
      classifySource: classifySource,
      isRefund: isRefund,
      refundRefId: refundRefId,
      isInternalTransfer: isInternalTransfer,
      reconciledRefId: reconciledRefId,
      reconciledReason: reconciledReason,
    );
  }

  OfflineTransaction copyWith({
    String? id,
    String? localId,
    String? accountId,
    String? name,
    String? date,
    String? amount,
    String? currency,
    String? nature,
    String? notes,
    String? categoryId,
    String? categoryName,
    bool? categoryProvided,
    String? merchantId,
    String? merchantName,
    bool? merchantProvided,
    List<String>? tagIds,
    List<String>? tagNames,
    bool? tagsProvided,
    String? amountDecimal,
    String? kind,
    bool? excluded,
    bool? splitParent,
    SyncStatus? syncStatus,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? occurredAt,
    int? amountCents,
    String? source,
    String? externalId,
    String? merchantOrderId,
    String? paymentMethod,
    String? rawType,
    String? rawStatus,
    String? productDesc,
    String? importBatchId,
    bool clearImportBatchId = false,
    int? userModifiedMask,
    String? classifySource,
    bool? isRefund,
    String? refundRefId,
    bool clearRefundRefId = false,
    bool? isInternalTransfer,
    String? reconciledRefId,
    bool clearReconciledRefId = false,
    String? reconciledReason,
  }) {
    // A new display amount without a new exact amount makes the cached exact
    // amount stale.
    final amountChanged = amount != null && amount != this.amount;
    return OfflineTransaction(
      id: id ?? this.id,
      localId: localId ?? this.localId,
      accountId: accountId ?? this.accountId,
      name: name ?? this.name,
      date: date ?? this.date,
      amount: amount ?? this.amount,
      currency: currency ?? this.currency,
      nature: nature ?? this.nature,
      notes: notes ?? this.notes,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      categoryProvided: categoryProvided ?? this.categoryProvided,
      merchantId: merchantId ?? this.merchantId,
      merchantName: merchantName ?? this.merchantName,
      merchantProvided: merchantProvided ?? this.merchantProvided,
      tagIds: tagIds ?? this.tagIds,
      tagNames: tagNames ?? this.tagNames,
      tagsProvided: tagsProvided ?? this.tagsProvided,
      amountDecimal:
          amountDecimal ?? (amountChanged ? null : this.amountDecimal),
      kind: kind ?? this.kind,
      excluded: excluded ?? this.excluded,
      splitParent: splitParent ?? this.splitParent,
      syncStatus: syncStatus ?? this.syncStatus,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      occurredAt: occurredAt ?? this.occurredAt,
      amountCents: amountCents ?? this.amountCents,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      merchantOrderId: merchantOrderId ?? this.merchantOrderId,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      rawType: rawType ?? this.rawType,
      rawStatus: rawStatus ?? this.rawStatus,
      productDesc: productDesc ?? this.productDesc,
      importBatchId:
          clearImportBatchId ? null : (importBatchId ?? this.importBatchId),
      userModifiedMask: userModifiedMask ?? this.userModifiedMask,
      classifySource: classifySource ?? this.classifySource,
      isRefund: isRefund ?? this.isRefund,
      refundRefId: clearRefundRefId ? null : (refundRefId ?? this.refundRefId),
      isInternalTransfer: isInternalTransfer ?? this.isInternalTransfer,
      reconciledRefId: clearReconciledRefId
          ? null
          : (reconciledRefId ?? this.reconciledRefId),
      reconciledReason: clearReconciledRefId
          ? null
          : (reconciledReason ?? this.reconciledReason),
    );
  }

  static SyncStatus _parseSyncStatus(String status) {
    switch (status) {
      case 'synced':
        return SyncStatus.synced;
      case 'pending':
        return SyncStatus.pending;
      case 'failed':
        return SyncStatus.failed;
      case 'pending_delete':
        return SyncStatus.pendingDelete;
      case 'local_only':
        return SyncStatus.localOnly;
      default:
        return SyncStatus.pending;
    }
  }

  static List<String> _decodeStringList(String? jsonText) {
    if (jsonText == null || jsonText.isEmpty) {
      return const [];
    }

    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is List) {
        return decoded
            .where((item) => item != null)
            .map((item) => item.toString())
            .toList();
      }
    } catch (_) {
      return const [];
    }

    return const [];
  }

  static int? _parseInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static bool? _decodeBool(Object? value) {
    if (value is bool) return value;
    if (value is int) return value != 0;
    return null;
  }

  static int? _encodeBool(bool? value) =>
      value == null ? null : (value ? 1 : 0);

  static String _syncStatusToString(SyncStatus status) {
    switch (status) {
      case SyncStatus.synced:
        return 'synced';
      case SyncStatus.pending:
        return 'pending';
      case SyncStatus.failed:
        return 'failed';
      case SyncStatus.pendingDelete:
        return 'pending_delete';
      case SyncStatus.localOnly:
        return 'local_only';
    }
  }
}
