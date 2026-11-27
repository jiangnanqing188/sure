import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../models/merchant_rule.dart';
import '../models/offline_transaction.dart';
import '../utils/wechat_amount_utils.dart';
import 'ai_assist_config_service.dart';
import 'ai_open_ai_client.dart';
import 'ai_payload_sanitizer.dart';
import 'chinese_keyword_classifier.dart';
import 'database_helper.dart';
import 'merchant_normalizer.dart';

/// Phase 4B receipt/bill screenshot OCR & draft booking service.
///
/// Enforces image magic-byte & size validation (PNG/JPEG/WEBP <= 4 MB),
/// explicit opt-in guard, integer-cents parsing, local classifier fallback
/// when the model returns an invalid category, same-day same-amount duplicate
/// warning before commit, and optional `merchant_rules` persistence.
class AiReceiptScannerService {
  static const int maxImageBytes = 4 * 1024 * 1024;
  static const String receiptSource = 'ai_receipt';

  AiReceiptScannerService({
    DatabaseHelper? dbHelper,
    AiAssistConfigService? configService,
    AiOpenAiClient? openAiClient,
    Uuid? uuid,
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _configService = configService ?? AiAssistConfigService.instance,
        _openAiClient = openAiClient ?? AiOpenAiClient(),
        _uuid = uuid ?? const Uuid();

  final DatabaseHelper _dbHelper;
  final AiAssistConfigService _configService;
  final AiOpenAiClient _openAiClient;
  final Uuid _uuid;

  static const String _visionSystemPrompt =
      '你是个人记账小票识别助手。请从消费小票或非标账单截图中提取单笔账单信息，并从给定分类列表中选择最合适的 category_id。'
      '必须严格返回 JSON 对象：'
      '{"occurred_at":"YYYY-MM-DDTHH:mm:ss","direction":"expense","amount":"38.50",'
      '"merchant_name":"商户名","product_desc":"商品说明","category_id":"...",'
      '"confidence":0.9,"reason":"简短中文说明","raw_snippet":"票据关键摘要"}。'
      'amount 必须是正数金额字符串（元）。';

  /// Validates magic bytes (PNG/JPEG/WEBP) and size limit (<= 4 MB), ignoring
  /// untrusted filename extensions.
  AiReceiptValidationResult validateImageBytes(
    Uint8List bytes,
    String fileName,
  ) {
    if (bytes.isEmpty) {
      return const AiReceiptValidationResult(
        valid: false,
        byteLength: 0,
        errorMessage: '所选图片文件为空',
      );
    }

    if (bytes.length > maxImageBytes) {
      return AiReceiptValidationResult(
        valid: false,
        byteLength: bytes.length,
        errorMessage: '图片大小超过 4 MB 上限，请压缩或裁剪后重试',
      );
    }

    final detected = _detectMagicFormat(bytes);
    if (detected == null) {
      return AiReceiptValidationResult(
        valid: false,
        byteLength: bytes.length,
        errorMessage: '文件格式不受支持，仅支持 PNG、JPG/JPEG、WEBP 图片',
      );
    }

    return AiReceiptValidationResult(
      valid: true,
      format: detected.format,
      mimeType: detected.mimeType,
      byteLength: bytes.length,
    );
  }

  /// Sends a single user-selected receipt image to the configured vision
  /// (or fallback text) model and builds an editable [AiReceiptDraft].
  Future<AiReceiptDraft> analyzeReceiptImage({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final validation = validateImageBytes(bytes, fileName);
    if (!validation.valid) {
      throw AiAssistException(
        AiErrorCode.invalidImage,
        validation.errorMessage ?? '图片校验失败',
      );
    }

    final config = await _configService.loadConfig();
    if (!config.enabled) {
      throw const AiAssistException(
        AiErrorCode.disabled,
        'AI 辅助功能未启用，未发起任何网络请求',
      );
    }
    final apiKey = await _configService.loadApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw const AiAssistException(
        AiErrorCode.missingApiKey,
        '尚未配置 API Key，请先在设置中填写',
      );
    }

    final db = await _dbHelper.database;
    final categories = await _loadActiveCategories(db);
    final merchantRules = await _loadEnabledMerchantRules(db);
    final categoryChoices = categories
        .where((c) => !c.isArchived && (c.isExpense || c.isIncome))
        .map((c) => {
              'id': c.id,
              'name': AiPayloadSanitizer.truncateSafe(
                AiPayloadSanitizer.scrubText(c.name),
                AiPayloadSanitizer.maxSummaryLength,
              ),
              'direction': c.direction,
            })
        .where((c) => (c['name'] as String).isNotEmpty)
        .toList(growable: false);

    final dataUri = 'data:${validation.mimeType};base64,${base64Encode(bytes)}';
    final responseJson = await _openAiClient.visionCompletionJson(
      config: config,
      apiKey: apiKey.trim(),
      systemPrompt: _visionSystemPrompt,
      userPrompt: jsonEncode({
        'task': 'extract_receipt_bill',
        'categories': categoryChoices,
      }),
      imageDataUri: dataUri,
    );

    final direction = _parseDirection(responseJson['direction']);
    final amountCents = _parseStrictNonNegativeCents(
      rawAmount: responseJson['amount'],
      rawAmountCents: responseJson['amount_cents'],
    );
    final occurredAt = _parseOccurredAt(responseJson['occurred_at']);
    final merchantName = _sanitizeDraftField(
      responseJson['merchant_name']?.toString(),
      maxLen: 60,
      fallback: '截图记账',
    );
    final productDesc = _sanitizeDraftField(
      responseJson['product_desc']?.toString(),
      maxLen: 80,
      fallback: '',
    );
    final rawSnippet = _sanitizeDraftField(
      responseJson['raw_snippet']?.toString(),
      maxLen: 120,
      fallback: '',
    );
    final reason = _sanitizeDraftField(
      responseJson['reason']?.toString(),
      maxLen: 80,
      fallback: 'AI 小票识别',
    );
    final confidence = _parseConfidence(responseJson['confidence']);

    final activeSameDirection = <String, LocalCategory>{
      for (final c in categories)
        if (!c.isArchived && c.direction == direction) c.id: c,
    };
    final requestedCatId = responseJson['category_id']?.toString().trim() ?? '';
    final modelCategory = activeSameDirection[requestedCatId];

    late final String resolvedCatId;
    late final String resolvedCatName;
    if (modelCategory != null) {
      resolvedCatId = modelCategory.id;
      resolvedCatName = modelCategory.name;
    } else {
      final fallback = ChineseKeywordClassifier.classify(
        nature: direction,
        isInternalTransfer: false,
        isRefund: false,
        normalizedMerchant: MerchantNormalizer.normalize(merchantName),
        rawCounterparty: merchantName,
        productDesc: productDesc.isNotEmpty ? productDesc : rawSnippet,
        merchantRules: merchantRules,
        categoryById: activeSameDirection,
      );
      resolvedCatId = fallback.categoryId;
      resolvedCatName = fallback.categoryName;
    }

    return AiReceiptDraft(
      occurredAt: occurredAt,
      direction: direction,
      amountCents: amountCents,
      merchantName: merchantName,
      productDesc: productDesc,
      suggestedCategoryId: resolvedCatId,
      suggestedCategoryName: resolvedCatName,
      confidence: confidence,
      reason: reason,
      rawSnippet: rawSnippet,
    );
  }

  /// Generates a deterministic deduplication ID based on date + direction +
  /// integer amount cents + normalized merchant SHA-256 (20 hex chars).
  static String buildDeterministicExternalId({
    required DateTime occurredAt,
    required String direction,
    required int amountCents,
    required String merchantName,
  }) {
    final dateStr = _formatDate(occurredAt);
    final normDirection = direction == 'income' ? 'income' : 'expense';
    final normalizedMerchant =
        MerchantNormalizer.normalize(merchantName) ??
            merchantName.trim().toLowerCase();
    final fingerprint =
        '$dateStr|$normDirection|$amountCents|$normalizedMerchant';
    final digest = sha256.convert(utf8.encode(fingerprint)).toString();
    return '${receiptSource}_${digest.substring(0, 20)}';
  }

  /// Persists an [AiReceiptDraft] to local SQLite.
  ///
  /// Unless [allowDuplicate] is `true`, checks for existing same-day,
  /// same-amount, same-direction records across all sources first and returns
  /// a duplicate warning result (`committed = false, isDuplicateConflict = true`)
  /// instead of silently writing a duplicate entry.
  Future<AiReceiptCommitResult> commitReceiptDraft({
    required AiReceiptDraft draft,
    bool rememberMerchant = true,
    bool allowDuplicate = false,
    String accountId = DatabaseHelper.defaultWechatAccountId,
  }) async {
    if (draft.amountCents <= 0) {
      throw ArgumentError.value(
        draft.amountCents,
        'draft.amountCents',
        'Receipt amount must be positive integer cents',
      );
    }

    final db = await _dbHelper.database;
    await _dbHelper.ensureV5Defaults();

    final dateStr = _formatDate(draft.occurredAt);
    final occurredAtIso = _formatIsoDateTime(draft.occurredAt);
    final direction = draft.direction == 'income' ? 'income' : 'expense';
    final baseExternalId = buildDeterministicExternalId(
      occurredAt: draft.occurredAt,
      direction: direction,
      amountCents: draft.amountCents,
      merchantName: draft.merchantName,
    );

    return await db.transaction<AiReceiptCommitResult>((txn) async {
      if (!allowDuplicate) {
        final duplicateRows = await txn.query(
          'transactions',
          columns: ['local_id', 'name', 'date', 'amount_cents', 'source'],
          where: 'date = ? AND amount_cents = ? AND nature = ? '
              'AND COALESCE(excluded, 0) = 0 '
              'AND is_refund = 0 AND is_internal_transfer = 0',
          whereArgs: [dateStr, draft.amountCents, direction],
          orderBy: 'created_at DESC',
        );

        final exactFingerprintRows = await txn.query(
          'transactions',
          columns: ['local_id', 'name', 'date', 'amount_cents', 'source'],
          where: 'account_id = ? AND source = ? AND external_id = ?',
          whereArgs: [accountId, receiptSource, baseExternalId],
          orderBy: 'created_at DESC',
        );

        final mergedRows = <Map<String, Object?>>[];
        final seenLocalIds = <String>{};
        for (final row in [...duplicateRows, ...exactFingerprintRows]) {
          final id = row['local_id'] as String?;
          if (id != null && seenLocalIds.add(id)) {
            mergedRows.add(row);
          }
        }

        if (mergedRows.isNotEmpty) {
          final candidates = mergedRows
              .map(
                (r) => AiReceiptDuplicateCandidate(
                  localId: r['local_id'] as String,
                  name: (r['name'] as String?) ?? '',
                  date: r['date'] as String,
                  amountCents: (r['amount_cents'] as num?)?.toInt() ?? 0,
                  source: r['source'] as String?,
                ),
              )
              .toList(growable: false);
          final message = duplicateRows.isNotEmpty
              ? '检测到 $dateStr 已存在 ${candidates.length} 笔同金额记录（如「${candidates.first.name}」），请确认是否仍要重复记账'
              : '检测到该小票指纹此前已入账过（如「${candidates.first.name}」），请确认是否仍要作为新消费入账';
          return AiReceiptCommitResult(
            committed: false,
            isDuplicateConflict: true,
            duplicateCandidates: candidates,
            externalId: baseExternalId,
            message: message,
          );
        }
      }

      final nowIso = DateTime.now().toIso8601String();

      await txn.insert(
        'accounts',
        {
          'id': accountId,
          'name': accountId == DatabaseHelper.defaultWechatAccountId
              ? DatabaseHelper.defaultWechatAccountName
              : accountId,
          'balance': '0.00',
          'currency': 'CNY',
          'classification': 'asset',
          'account_type': 'depository',
          'synced_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

      final resolvedCategory = await _resolveCommitCategory(
        txn: txn,
        categoryId: draft.suggestedCategoryId,
        direction: direction,
      );

      final resolvedExternalId = await _resolveUniqueReceiptExternalId(
        txn: txn,
        accountId: accountId,
        baseExternalId: baseExternalId,
        allowDuplicate: allowDuplicate,
      );

      final localId = _uuid.v4();
      final merchantDisplay = draft.merchantName.trim();
      final productDisplay = draft.productDesc.trim();
      final displayName = merchantDisplay.isNotEmpty
          ? merchantDisplay
          : (productDisplay.isNotEmpty ? productDisplay : '截图记账');

      final rowMap = <String, Object?>{
        'local_id': localId,
        'server_id': null,
        'account_id': accountId,
        'name': displayName,
        'date': dateStr,
        'amount': WechatAmountUtils.formatCentsPlain(draft.amountCents),
        'currency': 'CNY',
        'nature': direction,
        'notes': productDisplay.isNotEmpty ? productDisplay : null,
        'category_id': resolvedCategory.id,
        'category_name': resolvedCategory.name,
        'merchant_id': null,
        'merchant_name': merchantDisplay.isNotEmpty ? merchantDisplay : null,
        'tag_ids': '[]',
        'tag_names': '[]',
        'amount_decimal': WechatAmountUtils.formatAmountDecimal(
          cents: draft.amountCents,
          nature: direction,
        ),
        'kind': 'standard',
        'excluded': 0,
        'split_parent': 0,
        'sync_status': 'local_only',
        'created_at': nowIso,
        'updated_at': nowIso,
        'occurred_at': occurredAtIso,
        'amount_cents': draft.amountCents,
        'source': receiptSource,
        'external_id': resolvedExternalId,
        'merchant_order_id': null,
        'payment_method': null,
        'raw_type': '截图识账',
        'raw_status': 'AI 识图草稿确认入账',
        'product_desc': productDisplay.isNotEmpty ? productDisplay : null,
        'import_batch_id': null,
        'user_modified_mask': OfflineTransaction.maskCategory,
        'classify_source': receiptSource,
        'is_refund': 0,
        'refund_ref_id': null,
        'is_internal_transfer': 0,
        'reconciled_ref_id': null,
        'reconciled_reason': null,
      };

      await txn.insert(
        'transactions',
        rowMap,
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      final normalizedMerchant = MerchantNormalizer.normalize(displayName);
      if (rememberMerchant &&
          normalizedMerchant != null &&
          normalizedMerchant.isNotEmpty &&
          resolvedCategory.direction != 'special') {
        final updatedRules = await txn.update(
          'merchant_rules',
          {
            'category_id': resolvedCategory.id,
            'raw_merchant_sample': displayName,
            'priority': 100,
            'source': 'user',
            'updated_at': nowIso,
          },
          where:
              'normalized_merchant = ? AND direction = ? AND match_type = ? AND is_enabled = 1',
          whereArgs: [normalizedMerchant, resolvedCategory.direction, 'exact'],
        );
        if (updatedRules == 0) {
          await txn.insert('merchant_rules', {
            'id': _uuid.v4(),
            'normalized_merchant': normalizedMerchant,
            'raw_merchant_sample': displayName,
            'direction': resolvedCategory.direction,
            'category_id': resolvedCategory.id,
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

      final inserted = await txn.query(
        'transactions',
        where: 'local_id = ?',
        whereArgs: [localId],
        limit: 1,
      );
      final insertedTx = OfflineTransaction.fromDatabaseMap(inserted.first);
      return AiReceiptCommitResult(
        committed: true,
        isDuplicateConflict: false,
        transaction: insertedTx,
        externalId: insertedTx.externalId,
        message: '已确认入账「${insertedTx.name}」',
      );
    });
  }

  Future<LocalCategory> _resolveCommitCategory({
    required Transaction txn,
    required String categoryId,
    required String direction,
  }) async {
    final rows = await txn.query(
      'local_categories',
      where: 'id = ? AND is_archived = 0',
      whereArgs: [categoryId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final candidate = LocalCategory.fromDatabaseMap(rows.first);
      if (candidate.direction == direction) {
        return candidate;
      }
    }

    final fallbackId = direction == 'income'
        ? LocalCategory.otherIncomeCategoryId
        : LocalCategory.otherExpenseCategoryId;
    final fallbackRows = await txn.query(
      'local_categories',
      where: 'id = ?',
      whereArgs: [fallbackId],
      limit: 1,
    );
    if (fallbackRows.isNotEmpty) {
      return LocalCategory.fromDatabaseMap(fallbackRows.first);
    }
    final now = DateTime.now();
    return LocalCategory(
      id: fallbackId,
      name: direction == 'income'
          ? LocalCategory.otherIncomeCategoryName
          : LocalCategory.otherExpenseCategoryName,
      direction: direction,
      color: '#737373',
      lucideIcon: 'shapes',
      sortOrder: 999,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<String> _resolveUniqueReceiptExternalId({
    required Transaction txn,
    required String accountId,
    required String baseExternalId,
    required bool allowDuplicate,
  }) async {
    Future<bool> exists(String candidate) async {
      final rows = await txn.query(
        'transactions',
        columns: ['local_id'],
        where: 'account_id = ? AND source = ? AND external_id = ?',
        whereArgs: [accountId, receiptSource, candidate],
        limit: 1,
      );
      return rows.isNotEmpty;
    }

    if (!await exists(baseExternalId)) {
      return baseExternalId;
    }
    if (!allowDuplicate) {
      return baseExternalId;
    }
    for (var i = 2; i < 1000; i++) {
      final candidate = '${baseExternalId}_$i';
      if (!await exists(candidate)) {
        return candidate;
      }
    }
    return '${baseExternalId}_${_uuid.v4().substring(0, 8)}';
  }

  Future<List<LocalCategory>> _loadActiveCategories(DatabaseExecutor db) async {
    final rows = await db.query(
      'local_categories',
      where: 'is_archived = 0',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(LocalCategory.fromDatabaseMap).toList(growable: false);
  }

  Future<List<MerchantRule>> _loadEnabledMerchantRules(
    DatabaseExecutor db,
  ) async {
    final rows = await db.query(
      'merchant_rules',
      where: 'is_enabled = 1',
      orderBy: 'priority DESC, updated_at DESC',
    );
    return rows.map(MerchantRule.fromDatabaseMap).toList(growable: false);
  }

  static ({AiReceiptImageFormat format, String mimeType})? _detectMagicFormat(
    Uint8List bytes,
  ) {
    // PNG: 89 50 4E 47 0D 0A 1A 0A
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A) {
      return (format: AiReceiptImageFormat.png, mimeType: 'image/png');
    }

    // JPEG: FF D8 FF
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return (format: AiReceiptImageFormat.jpeg, mimeType: 'image/jpeg');
    }

    // WEBP: "RIFF" .... "WEBP"
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return (format: AiReceiptImageFormat.webp, mimeType: 'image/webp');
    }

    return null;
  }

  static String _parseDirection(Object? raw) {
    final text = raw?.toString().trim().toLowerCase() ?? '';
    if (text == 'income' || text == '收入') {
      return 'income';
    }
    return 'expense';
  }

  static final RegExp _negativeOrDashPattern =
      RegExp(r'[-−\u2212\u2012\u2013\u2014\uFF0D]');
  static final RegExp _accountingParenPattern = RegExp(r'[()（）]');
  static final RegExp _currencyWordPattern =
      RegExp(r'(?:RMB|CNY|USD|人民币)', caseSensitive: false);

  static int _parseStrictNonNegativeCents({
    Object? rawAmount,
    Object? rawAmountCents,
  }) {
    if (rawAmountCents != null) {
      if (rawAmountCents is int) {
        if (rawAmountCents < 0) {
          throw const AiAssistException(
            AiErrorCode.invalidResponse,
            '模型返回了负数金额（分），已拒绝',
          );
        }
        return rawAmountCents;
      }
      if (rawAmountCents is num &&
          (rawAmountCents.isNaN ||
              rawAmountCents.isInfinite ||
              rawAmountCents.isNegative)) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型返回了负数或不合法金额（分），已拒绝',
        );
      }
    }

    if (rawAmount == null) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '未能从图片中识别出有效金额',
      );
    }

    if (rawAmount is num) {
      if (rawAmount.isNaN || rawAmount.isInfinite || rawAmount.isNegative) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型返回的金额不合法',
        );
      }
      if (rawAmount == 0) return 0;
      final cents = WechatAmountUtils.parseWechatAmountCents(
        rawAmount.toStringAsFixed(2),
      );
      if (cents == null || cents < 0) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型返回的金额格式异常',
        );
      }
      return cents;
    }

    final text = rawAmount.toString().trim();
    if (text.isEmpty ||
        _negativeOrDashPattern.hasMatch(text) ||
        _accountingParenPattern.hasMatch(text)) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型返回的金额不合法或为负数',
      );
    }
    final cleaned = text
        .replaceAll(_currencyWordPattern, '')
        .replaceAll(RegExp(r'[¥￥$,\s元块]'), '')
        .trim();
    final cents = WechatAmountUtils.parseWechatAmountCents(cleaned);
    if (cents == null || cents < 0) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型返回的金额无法解析为有效分值',
      );
    }
    return cents;
  }

  static DateTime _parseOccurredAt(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      final normalized = raw.trim().replaceAll('/', '-').replaceFirst(' ', 'T');
      final parsed = DateTime.tryParse(normalized);
      if (parsed != null) {
        return parsed.isUtc ? parsed.toLocal() : parsed;
      }
    }
    return DateTime.now();
  }

  static String _sanitizeDraftField(
    String? raw, {
    required int maxLen,
    required String fallback,
  }) {
    final scrubbed = AiPayloadSanitizer.scrubText(raw);
    if (scrubbed.isEmpty) return fallback;
    return AiPayloadSanitizer.truncateSafe(scrubbed, maxLen);
  }

  static double _parseConfidence(Object? raw) {
    double? value;
    if (raw is num) {
      value = raw.toDouble();
    } else if (raw is String) {
      value = double.tryParse(raw.trim());
    }
    if (value == null || value.isNaN || value.isInfinite) {
      return 0.5;
    }
    return value.clamp(0.0, 1.0);
  }

  static String _formatDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}';
  }

  static String _formatIsoDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${_formatDate(dt)}T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}
