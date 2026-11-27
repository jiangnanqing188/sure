import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../models/offline_transaction.dart';
import 'ai_assist_config_service.dart';
import 'ai_open_ai_client.dart';
import 'ai_payload_sanitizer.dart';
import 'database_helper.dart';
import 'merchant_normalizer.dart';

/// Phase 4B optional AI category suggestion service for unclassified local
/// transactions, with strict privacy sanitization, anti-hallucination category
/// verification, batch merchant deduplication, and `merchant_rules` memory
/// persistence.
class AiCategorySuggestionService {
  AiCategorySuggestionService({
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

  static const String _systemPrompt =
      '你是个人记账分类助手。根据已脱敏的交易摘要，从给定的 categories 列表中选择最合适的一个 category_id。'
      '必须严格返回 JSON 对象：{"category_id":"...","confidence":0.85,"reason":"简短中文原因"}。'
      '严禁编造不在 categories 中的 category_id。';

  /// Queries local unclassified transactions eligible for AI suggestions
  /// (not excluded, not refund, not internal transfer, not split parent, and
  /// category not manually locked by `user_modified_mask`).
  Future<List<OfflineTransaction>> loadUnclassifiedTransactions({
    int limit = 30,
  }) async {
    final db = await _dbHelper.database;
    final safeLimit = limit < 1 ? 1 : limit;
    final rows = await db.query(
      'transactions',
      where: "classify_source = 'unclassified' "
          'AND COALESCE(excluded, 0) = 0 '
          'AND is_refund = 0 '
          'AND is_internal_transfer = 0 '
          'AND (user_modified_mask & ?) = 0 '
          'AND (split_parent IS NULL OR split_parent = 0)',
      whereArgs: [OfflineTransaction.maskCategory],
      orderBy:
          "date DESC, COALESCE(occurred_at, date || 'T00:00:00') DESC, created_at DESC",
      limit: safeLimit,
    );
    return rows.map(OfflineTransaction.fromDatabaseMap).toList(growable: false);
  }

  /// Requests a category suggestion for a single [transaction].
  /// Throws [AiAssistException] immediately (zero network calls) when disabled
  /// or missing an API key, or when the model outputs an unknown category ID.
  Future<AiCategorySuggestion> suggestForTransaction(
    OfflineTransaction transaction,
  ) async {
    final auth = await _requireEnabledConfigAndKey();
    final categories = await _loadActiveCategories();

    final sanitized = AiPayloadSanitizer.sanitizeOfflineTransaction(
      transaction,
      availableCategories: categories,
      sendExactAmount: auth.config.sendExactAmount,
    );
    final validById = _buildValidCategoryMap(
      categories: categories,
      direction: sanitized.direction,
    );
    if (validById.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '本地暂无可用的同方向分类',
      );
    }

    final responseJson = await _openAiClient.chatCompletionJson(
      config: auth.config,
      apiKey: auth.apiKey,
      systemPrompt: _systemPrompt,
      userPrompt: jsonEncode(sanitized.toJson()),
    );

    return _buildValidatedSuggestion(
      transaction: transaction,
      sanitizedInput: sanitized,
      responseJson: responseJson,
      validById: validById,
      fromBatchDedup: false,
    );
  }

  /// Requests category suggestions for [transactions], deduplicating API calls
  /// by `(direction, normalizedMerchant)` so repeated merchants cost 1 call.
  Future<AiBatchSuggestionResult> suggestBatch(
    List<OfflineTransaction> transactions,
  ) async {
    final auth = await _requireEnabledConfigAndKey();
    if (transactions.isEmpty) {
      return AiBatchSuggestionResult.empty;
    }

    final categories = await _loadActiveCategories();
    final suggestions = <AiCategorySuggestion>[];
    final errors = <String, AiAssistException>{};

    // Group transactions by dedup key: normalized merchant + direction
    // (or summary + direction when merchant is empty).
    final groups = <String, List<_PreparedBatchItem>>{};
    for (final tx in transactions) {
      final sanitized = AiPayloadSanitizer.sanitizeOfflineTransaction(
        tx,
        availableCategories: categories,
        sendExactAmount: auth.config.sendExactAmount,
      );
      final groupKey = _batchDedupKey(
        txLocalId: tx.localId,
        sanitized: sanitized,
      );
      groups.putIfAbsent(groupKey, () => []).add(
            _PreparedBatchItem(transaction: tx, sanitized: sanitized),
          );
    }

    var apiCallCount = 0;
    for (final entry in groups.entries) {
      final items = entry.value;
      final representative = items.first;
      final validById = _buildValidCategoryMap(
        categories: categories,
        direction: representative.sanitized.direction,
      );
      if (validById.isEmpty) {
        const err = AiAssistException(
          AiErrorCode.invalidResponse,
          '本地暂无可用的同方向分类',
        );
        for (final item in items) {
          errors[item.transaction.localId] = err;
        }
        continue;
      }

      try {
        apiCallCount++;
        final responseJson = await _openAiClient.chatCompletionJson(
          config: auth.config,
          apiKey: auth.apiKey,
          systemPrompt: _systemPrompt,
          userPrompt: jsonEncode(representative.sanitized.toJson()),
        );

        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          suggestions.add(
            _buildValidatedSuggestion(
              transaction: item.transaction,
              sanitizedInput: item.sanitized,
              responseJson: responseJson,
              validById: validById,
              fromBatchDedup: i > 0,
            ),
          );
        }
      } on AiAssistException catch (e) {
        if (e.code == AiErrorCode.unauthorized ||
            e.code == AiErrorCode.rateLimited ||
            e.code == AiErrorCode.disabled ||
            e.code == AiErrorCode.missingApiKey ||
            e.code == AiErrorCode.invalidBaseUrl ||
            e.code == AiErrorCode.invalidModel) {
          rethrow;
        }
        for (final item in items) {
          errors[item.transaction.localId] = e;
        }
      }
    }

    return AiBatchSuggestionResult(
      suggestions: suggestions,
      errorsByTransactionId: errors,
      apiCallCount: apiCallCount,
      totalRequested: transactions.length,
    );
  }

  /// Commits an accepted AI category suggestion in a SQLite transaction, sets
  /// the category protection bit in `user_modified_mask`, and optionally
  /// updates/inserts `merchant_rules` so future imports classify offline.
  Future<OfflineTransaction> acceptSuggestion({
    required String transactionId,
    required String categoryId,
    bool rememberMerchant = true,
  }) async {
    final db = await _dbHelper.database;
    return await db.transaction((txn) async {
      final txRows = await txn.query(
        'transactions',
        where: 'local_id = ?',
        whereArgs: [transactionId],
        limit: 1,
      );
      if (txRows.isEmpty) {
        throw StateError('Transaction not found: $transactionId');
      }
      final existing = OfflineTransaction.fromDatabaseMap(txRows.first);
      if (existing.isRefund || existing.isInternalTransfer) {
        throw StateError(
          'Cannot apply AI category suggestion to refund or internal transfer transaction: $transactionId',
        );
      }

      final catRows = await txn.query(
        'local_categories',
        where: 'id = ? AND is_archived = 0',
        whereArgs: [categoryId],
        limit: 1,
      );
      if (catRows.isEmpty) {
        throw StateError('Category not found or archived: $categoryId');
      }
      final category = LocalCategory.fromDatabaseMap(catRows.first);
      if (category.direction == 'special' ||
          category.direction != existing.nature) {
        throw StateError(
          'Category direction mismatch: ${category.direction} vs ${existing.nature}',
        );
      }

      final nowIso = DateTime.now().toIso8601String();
      final nextMask =
          existing.userModifiedMask | OfflineTransaction.maskCategory;

      await txn.update(
        'transactions',
        {
          'category_id': category.id,
          'category_name': category.name,
          'classify_source': 'ai_accepted',
          'user_modified_mask': nextMask,
          'updated_at': nowIso,
        },
        where: 'local_id = ?',
        whereArgs: [transactionId],
      );

      final rawMerchantSample =
          (existing.merchantName != null && existing.merchantName!.trim().isNotEmpty)
              ? existing.merchantName!.trim()
              : existing.name.trim();
      final normalizedMerchant =
          MerchantNormalizer.normalize(rawMerchantSample);

      if (rememberMerchant &&
          normalizedMerchant != null &&
          normalizedMerchant.isNotEmpty &&
          category.direction != 'special') {
        final ruleDirection = category.direction;
        final updatedRules = await txn.update(
          'merchant_rules',
          {
            'category_id': category.id,
            'raw_merchant_sample': rawMerchantSample,
            'priority': 100,
            'source': 'user',
            'updated_at': nowIso,
          },
          where:
              'normalized_merchant = ? AND direction = ? AND match_type = ? AND is_enabled = 1',
          whereArgs: [normalizedMerchant, ruleDirection, 'exact'],
        );
        if (updatedRules == 0) {
          await txn.insert('merchant_rules', {
            'id': _uuid.v4(),
            'normalized_merchant': normalizedMerchant,
            'raw_merchant_sample': rawMerchantSample,
            'direction': ruleDirection,
            'category_id': category.id,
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
        whereArgs: [transactionId],
        limit: 1,
      );
      return OfflineTransaction.fromDatabaseMap(updatedRows.first);
    });
  }

  Future<({AiAssistConfig config, String apiKey})>
      _requireEnabledConfigAndKey() async {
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
    return (config: config, apiKey: apiKey.trim());
  }

  Future<List<LocalCategory>> _loadActiveCategories() async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'local_categories',
      where: 'is_archived = 0',
      orderBy: 'sort_order ASC, created_at ASC',
    );
    return rows.map(LocalCategory.fromDatabaseMap).toList(growable: false);
  }

  Map<String, LocalCategory> _buildValidCategoryMap({
    required List<LocalCategory> categories,
    required String direction,
  }) {
    final map = <String, LocalCategory>{};
    for (final c in categories) {
      if (!c.isArchived && c.direction == direction) {
        map[c.id] = c;
      }
    }
    return map;
  }

  AiCategorySuggestion _buildValidatedSuggestion({
    required OfflineTransaction transaction,
    required AiSanitizedTransactionPayload sanitizedInput,
    required Map<String, dynamic> responseJson,
    required Map<String, LocalCategory> validById,
    required bool fromBatchDedup,
  }) {
    final rawCategoryId = responseJson['category_id']?.toString().trim() ?? '';
    final matchedCategory = validById[rawCategoryId];
    if (matchedCategory == null) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型返回的分类 ID 不存在于本机有效分类列表中',
      );
    }

    final confidence = _parseConfidence(responseJson['confidence']);
    final rawReason = responseJson['reason']?.toString().trim() ?? '';
    final safeReason = AiPayloadSanitizer.scrubText(rawReason);

    return AiCategorySuggestion(
      transactionId: transaction.localId,
      normalizedMerchant: sanitizedInput.merchant.isEmpty
          ? null
          : sanitizedInput.merchant,
      suggestedCategoryId: matchedCategory.id,
      suggestedCategoryName: matchedCategory.name,
      confidence: confidence,
      reason: safeReason.isEmpty ? '模型推荐分类' : safeReason,
      sanitizedInput: sanitizedInput,
      fromBatchDedup: fromBatchDedup,
    );
  }

  static String _batchDedupKey({
    required String txLocalId,
    required AiSanitizedTransactionPayload sanitized,
  }) {
    if (sanitized.merchant.isNotEmpty) {
      return 'm::${sanitized.direction}::${sanitized.merchant}';
    }
    if (sanitized.summary.isNotEmpty) {
      return 's::${sanitized.direction}::${sanitized.summary}';
    }
    return 'tx::$txLocalId';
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
}

class _PreparedBatchItem {
  final OfflineTransaction transaction;
  final AiSanitizedTransactionPayload sanitized;

  const _PreparedBatchItem({
    required this.transaction,
    required this.sanitized,
  });
}
