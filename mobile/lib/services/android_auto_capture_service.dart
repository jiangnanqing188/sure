import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/auto_capture_models.dart';
import '../models/local_category.dart';
import '../models/merchant_rule.dart';
import '../models/offline_transaction.dart';
import '../utils/wechat_amount_utils.dart';
import 'chinese_keyword_classifier.dart';
import 'database_helper.dart';
import 'log_service.dart';
import 'notification_transaction_parser.dart';

/// Coordinates Android-native auto-capture channels:
/// 1) System Share (`ACTION_SEND` / `ACTION_VIEW`) bill file handoff.
/// 2) `NotificationListenerService` offline queue ingestion with exact
///    fingerprint dedup + ±10 minute dedup against official WeChat/Bank bills.
class AndroidAutoCaptureService {
  AndroidAutoCaptureService({
    DatabaseHelper? dbHelper,
    MethodChannel? channel,
    Uuid? uuid,
  })  : _dbHelper = dbHelper ?? DatabaseHelper.instance,
        _channel = channel ?? const MethodChannel(channelName),
        _uuid = uuid ?? const Uuid();

  static const String channelName = 'am.sure.mobile/auto_capture';
  static const Duration officialAlignWindow = Duration(minutes: 10);

  static final AndroidAutoCaptureService instance = AndroidAutoCaptureService();

  final DatabaseHelper _dbHelper;
  final MethodChannel _channel;
  final Uuid _uuid;
  final LogService _log = LogService.instance;

  final StreamController<SharedBillPayload> _sharedFileController =
      StreamController<SharedBillPayload>.broadcast();
  final StreamController<NotificationIngestResult> _ingestController =
      StreamController<NotificationIngestResult>.broadcast();

  bool _handlerAttached = false;

  Stream<SharedBillPayload> get sharedFileStream =>
      _sharedFileController.stream;
  Stream<NotificationIngestResult> get ingestStream => _ingestController.stream;

  bool get isSupportedPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Attaches MethodChannel callbacks for warm-start share intents and live
  /// notifications. Safe to call multiple times (idempotent).
  void attachNativeListeners() {
    if (_handlerAttached || !isSupportedPlatform) return;
    _handlerAttached = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onSharedBillFile':
          final args = call.arguments;
          if (args is Map) {
            final payload = await _readAndCleanupTempSharedFile(args);
            if (payload != null) {
              _sharedFileController.add(payload);
            }
          }
          break;
        case 'onNotificationQueued':
          await drainAndIngestNativeQueue();
          break;
      }
    });
  }

  /// Reads and consumes any shared bill file received during Android cold start.
  Future<SharedBillPayload?> consumePendingSharedFile() async {
    if (!isSupportedPlatform) return null;
    try {
      final raw = await _channel.invokeMethod<dynamic>('consumePendingSharedFile');
      if (raw is Map) {
        return _readAndCleanupTempSharedFile(raw);
      }
      return null;
    } on MissingPluginException {
      return null;
    } catch (e) {
      _log.warning(
        'AutoCapture',
        'Failed to consume pending shared file: ${e.runtimeType}',
      );
      return null;
    }
  }

  Future<SharedBillPayload?> _readAndCleanupTempSharedFile(
    Map<Object?, Object?> raw,
  ) async {
    final path = raw['path']?.toString();
    final name = raw['name']?.toString() ?? 'shared_bill.csv';
    if (path == null || path.isEmpty) return null;
    final file = File(path);
    try {
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) return null;
      return SharedBillPayload(name: name, bytes: bytes);
    } catch (e) {
      _log.warning('AutoCapture', 'Failed to read shared temp file: ${e.runtimeType}');
      return null;
    } finally {
      try {
        if (await file.exists()) {
          await file.delete();
        }
      } catch (_) {}
    }
  }

  Future<bool> isNotificationListenerEnabled() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>('isNotificationListenerEnabled') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> openNotificationListenerSettings() async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel
              .invokeMethod<bool>('openNotificationListenerSettings') ??
          false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<AutoCaptureConfig> getConfig() async {
    if (!isSupportedPlatform) return const AutoCaptureConfig();
    try {
      final raw =
          await _channel.invokeMethod<Map<Object?, Object?>>('getAutoCaptureConfig');
      return AutoCaptureConfig.fromMap(raw);
    } on MissingPluginException {
      return const AutoCaptureConfig();
    }
  }

  Future<void> setConfig(AutoCaptureConfig config) async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('setAutoCaptureConfig', config.toMap());
    } on MissingPluginException {
      // No-op in non-Android test environments.
    }
  }

  /// Drains notifications buffered by `SureNotificationListenerService` and
  /// ingests them into local SQLite.
  Future<NotificationIngestResult> drainAndIngestNativeQueue() async {
    if (!isSupportedPlatform) return NotificationIngestResult.empty;
    try {
      final rawList =
          await _channel.invokeMethod<List<dynamic>>('drainQueuedNotifications');
      if (rawList == null || rawList.isEmpty) {
        return NotificationIngestResult.empty;
      }
      final notifications = rawList
          .whereType<Map<Object?, Object?>>()
          .map(CapturedNotificationRaw.fromMap)
          .toList(growable: false);
      final result = await ingestNotifications(notifications);
      if (result.insertedCount > 0) {
        _ingestController.add(result);
      }
      return result;
    } on MissingPluginException {
      return NotificationIngestResult.empty;
    } catch (e) {
      _log.warning('AutoCapture', 'Failed to drain native queue: ${e.runtimeType}');
      return NotificationIngestResult.empty;
    }
  }

  /// Pure Dart + SQLite ingestion pipeline (directly testable in `sqflite_common_ffi`).
  ///
  /// For every captured notification:
  /// 1) Parses WeChat/Bank payment structure (skips chats/OTPs/ads).
  /// 2) Ensures target local account exists (idempotent).
  /// 3) Checks ±10 min window for an already-imported official bill (`wechat`/`bank`)
  ///    with the same `amount_cents` & `nature` -> skips to avoid double counting.
  /// 4) Classifies via `merchant_rules` -> `ChineseKeywordClassifier`.
  /// 5) Inserts with `ConflictAlgorithm.ignore` on `(account_id, source, external_id)`.
  Future<NotificationIngestResult> ingestNotifications(
    List<CapturedNotificationRaw> notifications,
  ) async {
    if (notifications.isEmpty) return NotificationIngestResult.empty;

    final db = await _dbHelper.database;
    await _dbHelper.ensureV5Defaults();

    final catRows = await db.query('local_categories', where: 'is_archived = 0');
    final categoryById = <String, LocalCategory>{
      for (final row in catRows)
        row['id'] as String: LocalCategory.fromDatabaseMap(row),
    };
    final ruleRows = await db.query(
      'merchant_rules',
      where: 'is_enabled = 1',
      orderBy: 'priority DESC, updated_at DESC',
    );
    final merchantRules =
        ruleRows.map(MerchantRule.fromDatabaseMap).toList(growable: false);

    var inserted = 0;
    var skippedDup = 0;
    var skippedOfficial = 0;
    var ignored = 0;

    await db.transaction((txn) async {
      final nowIso = DateTime.now().toIso8601String();

      for (final raw in notifications) {
        final parsed = NotificationTransactionParser.parse(raw);
        if (parsed == null) {
          ignored++;
          continue;
        }

        // Ensure target local account exists (idempotent).
        await txn.insert(
          'accounts',
          {
            'id': parsed.accountId,
            'name': parsed.accountName,
            'balance': '0.00',
            'currency': 'CNY',
            'classification': 'asset',
            'account_type': 'depository',
            'synced_at': nowIso,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        // Guard: if the official bill was already imported for this transaction
        // within ±10 minutes with matching amount & direction, do not insert a
        // duplicate notification entry.
        final officialSource =
            parsed.source == 'wechat_notify' ? 'wechat' : 'bank';
        final windowStart =
            _formatIsoDateTime(parsed.occurredAt.subtract(officialAlignWindow));
        final windowEnd =
            _formatIsoDateTime(parsed.occurredAt.add(officialAlignWindow));

        final existingOfficial = await txn.query(
          'transactions',
          columns: ['local_id'],
          where: 'account_id = ? AND source = ? AND amount_cents = ? '
              'AND nature = ? AND is_refund = ? '
              'AND COALESCE(occurred_at, date || \'T00:00:00\') >= ? '
              'AND COALESCE(occurred_at, date || \'T00:00:00\') <= ?',
          whereArgs: [
            parsed.accountId,
            officialSource,
            parsed.amountCents,
            parsed.nature,
            parsed.isRefund ? 1 : 0,
            windowStart,
            windowEnd,
          ],
          limit: 1,
        );
        if (existingOfficial.isNotEmpty) {
          skippedOfficial++;
          continue;
        }

        final classification = ChineseKeywordClassifier.classify(
          nature: parsed.nature,
          isInternalTransfer: parsed.isInternalTransfer,
          isRefund: parsed.isRefund,
          normalizedMerchant: parsed.normalizedMerchant,
          rawCounterparty: parsed.counterparty,
          productDesc: parsed.rawSummary,
          rawType: parsed.rawType,
          merchantRules: merchantRules,
          categoryById: categoryById,
        );

        final rowId = await txn.insert(
          'transactions',
          {
            'local_id': _uuid.v4(),
            'server_id': null,
            'account_id': parsed.accountId,
            'name': parsed.displayName,
            'date': parsed.date,
            'amount': WechatAmountUtils.formatCentsPlain(parsed.amountCents),
            'currency': 'CNY',
            'nature': parsed.nature,
            'notes': null,
            'category_id': classification.categoryId,
            'category_name': classification.categoryName,
            'merchant_id': null,
            'merchant_name': parsed.counterparty,
            'tag_ids': '[]',
            'tag_names': '[]',
            'amount_decimal': WechatAmountUtils.formatAmountDecimal(
              cents: parsed.amountCents,
              nature: parsed.nature,
            ),
            'kind': parsed.isInternalTransfer ? 'funds_movement' : 'standard',
            'excluded': parsed.isInternalTransfer ? 1 : 0,
            'split_parent': 0,
            'sync_status': 'local_only',
            'created_at': nowIso,
            'updated_at': nowIso,
            'occurred_at': parsed.occurredAtIso,
            'amount_cents': parsed.amountCents,
            'source': parsed.source,
            'external_id': parsed.externalId,
            'merchant_order_id': null,
            'payment_method': parsed.paymentMethod,
            'raw_type': parsed.rawType,
            'raw_status': '通知自动捕获',
            'product_desc': parsed.rawSummary,
            'import_batch_id': null,
            'user_modified_mask': 0,
            'classify_source': classification.classifySource,
            'is_refund': parsed.isRefund ? 1 : 0,
            'refund_ref_id': null,
            'is_internal_transfer': parsed.isInternalTransfer ? 1 : 0,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );

        if (rowId <= 0) {
          skippedDup++;
        } else {
          inserted++;
          if (classification.matchedRuleId != null) {
            await txn.rawUpdate(
              'UPDATE merchant_rules '
              'SET hit_count = hit_count + 1, last_hit_at = ? '
              'WHERE id = ?',
              [nowIso, classification.matchedRuleId],
            );
          }
        }
      }
    });

    return NotificationIngestResult(
      totalReceived: notifications.length,
      insertedCount: inserted,
      skippedDuplicateCount: skippedDup,
      skippedOfficialAlignedCount: skippedOfficial,
      ignoredNonTransactionCount: ignored,
    );
  }

  /// Queries recent transactions captured via Android notifications.
  Future<List<OfflineTransaction>> getRecentCapturedTransactions({
    int limit = 30,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'transactions',
      where: "source IN ('wechat_notify', 'bank_notify')",
      orderBy:
          'date DESC, COALESCE(occurred_at, date || \'T00:00:00\') DESC, created_at DESC',
      limit: limit,
    );
    return rows.map(OfflineTransaction.fromDatabaseMap).toList(growable: false);
  }

  static String _formatIsoDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}'
        'T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }
}
