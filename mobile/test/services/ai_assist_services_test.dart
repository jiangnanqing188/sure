import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/ai_assist_models.dart';
import 'package:sure_mobile/models/cash_flow.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/models/merchant_rule.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/services/ai_assist_config_service.dart';
import 'package:sure_mobile/services/ai_category_suggestion_service.dart';
import 'package:sure_mobile/services/ai_open_ai_client.dart';
import 'package:sure_mobile/services/ai_receipt_scanner_service.dart';
import 'package:sure_mobile/services/chinese_keyword_classifier.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/services/wechat_bill_parser.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

class _StubSecretStorage implements AiSecretStorage {
  final Map<String, String> _values = {};

  @override
  Future<void> delete({required String key}) async => _values.remove(key);

  @override
  Future<String?> read({required String key}) async => _values[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }
}

Uint8List _minimalPngBytes() => Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    ]);

Uint8List _minimalJpegBytes() => Uint8List.fromList([
      0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46,
    ]);

Uint8List _minimalWebpBytes() => Uint8List.fromList([
      0x52, 0x49, 0x46, 0x46, // RIFF
      0x24, 0x00, 0x00, 0x00,
      0x57, 0x45, 0x42, 0x50, // WEBP
      0x56, 0x50, 0x38, 0x20,
    ]);

http.Response _utf8JsonResponse(Object body, [int statusCode = 200]) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      statusCode,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

Future<void> _insertTestTx(
  Database db, {
  required String localId,
  required String name,
  String? merchantName,
  String? productDesc,
  String date = '2026-11-20',
  int amountCents = 3500,
  String nature = 'expense',
  String source = 'wechat',
  String? externalId,
  String classifySource = 'unclassified',
  String? categoryId,
  String? categoryName,
  int userModifiedMask = 0,
  int excluded = 0,
  int isRefund = 0,
  int isInternalTransfer = 0,
}) async {
  final nowIso = '${date}T12:00:00';
  final plain = (amountCents / 100).toStringAsFixed(2);
  await db.insert('transactions', {
    'local_id': localId,
    'server_id': null,
    'account_id': DatabaseHelper.defaultWechatAccountId,
    'name': name,
    'date': date,
    'amount': plain,
    'currency': 'CNY',
    'nature': nature,
    'notes': null,
    'category_id': categoryId ??
        (nature == 'income'
            ? LocalCategory.otherIncomeCategoryId
            : LocalCategory.otherExpenseCategoryId),
    'category_name': categoryName ??
        (nature == 'income'
            ? LocalCategory.otherIncomeCategoryName
            : LocalCategory.otherExpenseCategoryName),
    'merchant_id': null,
    'merchant_name': merchantName,
    'tag_ids': '[]',
    'tag_names': '[]',
    'amount_decimal': nature == 'income' ? '-$plain' : plain,
    'kind': isInternalTransfer == 1 ? 'funds_movement' : 'standard',
    'excluded': excluded,
    'split_parent': 0,
    'sync_status': 'local_only',
    'created_at': nowIso,
    'updated_at': nowIso,
    'occurred_at': nowIso,
    'amount_cents': amountCents,
    'source': source,
    'external_id': externalId,
    'merchant_order_id': null,
    'payment_method': '零钱',
    'raw_type': '商户消费',
    'raw_status': '支付成功',
    'product_desc': productDesc,
    'import_batch_id': 'batch-1',
    'user_modified_mask': userModifiedMask,
    'classify_source': classifySource,
    'is_refund': isRefund,
    'refund_ref_id': null,
    'is_internal_transfer': isInternalTransfer,
    'reconciled_ref_id': null,
    'reconciled_reason': null,
  });
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late Database db;
  late _StubSecretStorage secretStorage;
  late AiAssistConfigService configService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
    dbHelper = DatabaseHelper.isolated();
    db = await dbHelper.openAtPathForTest(inMemoryDatabasePath);
    secretStorage = _StubSecretStorage();
    configService = AiAssistConfigService(secretStorage: secretStorage);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  group('AiCategorySuggestionService', () {
    test('loadUnclassifiedTransactions filters out excluded, refund, transfer, locked, and already-classified rows', () async {
      await _insertTestTx(
        db,
        localId: 'tx_valid',
        name: '未知精品咖啡馆',
        merchantName: '未知精品咖啡馆',
        classifySource: 'unclassified',
      );
      await _insertTestTx(
        db,
        localId: 'tx_locked',
        name: '已锁分类店',
        classifySource: 'unclassified',
        userModifiedMask: OfflineTransaction.maskCategory,
      );
      await _insertTestTx(
        db,
        localId: 'tx_excluded',
        name: '已排除账单',
        classifySource: 'unclassified',
        excluded: 1,
      );
      await _insertTestTx(
        db,
        localId: 'tx_refund',
        name: '退款账单',
        classifySource: 'unclassified',
        isRefund: 1,
      );
      await _insertTestTx(
        db,
        localId: 'tx_transfer',
        name: '零钱提现',
        classifySource: 'unclassified',
        isInternalTransfer: 1,
      );
      await _insertTestTx(
        db,
        localId: 'tx_classified',
        name: '星巴克',
        classifySource: 'keyword_rule',
        categoryId: 'cat_exp_dining',
        categoryName: '餐饮美食',
      );

      final service = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
      );
      final list = await service.loadUnclassifiedTransactions();
      expect(list.map((e) => e.localId).toList(), ['tx_valid']);
    });

    test('blocks all network requests when disabled or missing API key', () async {
      await _insertTestTx(
        db,
        localId: 'tx_1',
        name: '街角小馆',
        merchantName: '街角小馆',
      );

      var httpCalls = 0;
      final client = AiOpenAiClient(
        httpClient: MockClient((request) async {
          httpCalls++;
          return http.Response('{}', 200);
        }),
      );
      final service = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: client,
      );
      final tx = (await service.loadUnclassifiedTransactions()).single;

      await expectLater(
        service.suggestForTransaction(tx),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.disabled),
        ),
      );
      await expectLater(
        service.suggestBatch([tx]),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.disabled),
        ),
      );
      expect(httpCalls, 0);
    });

    test('sanitizes outbound payload, validates category against local same-direction DB, and blocks hallucinated IDs', () async {
      await configService.saveConfig(const AiAssistConfig(enabled: true));
      await configService.saveApiKey('sk-mock-key-1234');

      await _insertTestTx(
        db,
        localId: 'tx_dirty',
        name: '巷口面馆(高新店) 13812345678',
        merchantName: '微信支付-巷口面馆(高新店)',
        productDesc: '牛肉面 余额¥2,100.00 卡号6222021001009988 单号4200002498202611200000000001',
        amountCents: 2600,
        externalId: '4200002498202611200000000001',
      );
      final tx = (await AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
      ).loadUnclassifiedTransactions())
          .single;

      // 1. Valid category response
      final validClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          final reqMap = jsonDecode(request.body) as Map<String, dynamic>;
          final userMsg = (reqMap['messages'] as List).last['content'] as String;
          expect(userMsg, isNot(contains('13812345678')));
          expect(userMsg, isNot(contains('6222021001009988')));
          expect(userMsg, isNot(contains('4200002498202611200000000001')));
          expect(userMsg, isNot(contains('2,100.00')));
          expect(userMsg, isNot(contains('tx_dirty')));
          expect(userMsg, contains('20-50元'));

          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'category_id': 'cat_exp_dining',
                    'confidence': 1.5, // should clamp to 1.0
                    'reason': '面馆餐饮消费',
                  }),
                },
              },
            ],
          });
        }),
      );
      final validService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: validClient,
      );
      final suggestion = await validService.suggestForTransaction(tx);
      expect(suggestion.suggestedCategoryId, 'cat_exp_dining');
      expect(suggestion.suggestedCategoryName, '餐饮美食');
      expect(suggestion.confidence, 1.0);
      expect(suggestion.sanitizedInput.merchant, '巷口面馆');

      // 2. Hallucinated category ID must be rejected
      final hallucinatedClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'category_id': 'cat_hallucinated_999',
                    'confidence': 0.9,
                    'reason': '幻觉分类',
                  }),
                },
              },
            ],
          });
        }),
      );
      final hallucinatedService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: hallucinatedClient,
      );
      await expectLater(
        hallucinatedService.suggestForTransaction(tx),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.invalidResponse),
        ),
      );

      // 3. Wrong-direction category ID (income category for expense tx) must be rejected
      final wrongDirClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'category_id': 'cat_inc_salary',
                    'confidence': 0.8,
                    'reason': '跨方向错误',
                  }),
                },
              },
            ],
          });
        }),
      );
      final wrongDirService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: wrongDirClient,
      );
      await expectLater(
        wrongDirService.suggestForTransaction(tx),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.invalidResponse),
        ),
      );
    });

    test('suggestBatch deduplicates repeated normalized merchants across branches to save tokens', () async {
      await configService.saveConfig(const AiAssistConfig(enabled: true));
      await configService.saveApiKey('sk-mock-key-1234');

      await _insertTestTx(
        db,
        localId: 'b1',
        name: '云朵烘焙(朝阳店)',
        merchantName: '云朵烘焙(朝阳店)',
        amountCents: 2800,
      );
      await _insertTestTx(
        db,
        localId: 'b2',
        name: '云朵烘焙(海淀店)',
        merchantName: '微信支付-云朵烘焙(海淀店)',
        amountCents: 3600,
      );
      await _insertTestTx(
        db,
        localId: 'b3',
        name: '未知工作室',
        merchantName: '未知工作室',
        nature: 'income',
        amountCents: 80000,
      );

      var apiCalls = 0;
      final client = AiOpenAiClient(
        httpClient: MockClient((request) async {
          apiCalls++;
          final reqBody = jsonDecode(request.body) as Map<String, dynamic>;
          final userPayload = jsonDecode(
            (reqBody['messages'] as List).last['content'] as String,
          ) as Map<String, dynamic>;
          final catId = userPayload['direction'] == 'income'
              ? 'cat_inc_side'
              : 'cat_exp_dining';
          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'category_id': catId,
                    'confidence': 0.88,
                    'reason': '批量匹配',
                  }),
                },
              },
            ],
          });
        }),
      );

      final service = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: client,
      );
      final txs = await service.loadUnclassifiedTransactions();
      final batchResult = await service.suggestBatch(txs);

      expect(apiCalls, 2);
      expect(batchResult.apiCallCount, 2);
      expect(batchResult.deduplicatedSavedCalls, 1);
      expect(batchResult.suggestions.length, 3);
      expect(batchResult.errorsByTransactionId, isEmpty);
    });

    test('acceptSuggestion updates transaction with user_modified_mask, writes merchant_rules, hits offline next time, and survives re-import', () async {
      const wechatCsv = '''
微信支付账单明细
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-11-20 09:00:00,商户消费,青苔手冲馆(望京店),手冲豆,支出,¥45.00,零钱,支付成功,4200002498202611209999000001,M901,/
''';
      final importService = WechatImportService(dbHelper: dbHelper);
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(wechatCsv)),
        fileName: 'wechat_unclassified.csv',
      );
      await importService.commitImportBatch(preview);

      final suggestionService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
      );
      final unclassified =
          await suggestionService.loadUnclassifiedTransactions();
      expect(unclassified.length, 1);
      final targetTx = unclassified.single;
      expect(targetTx.classifySource, 'unclassified');

      final updated = await suggestionService.acceptSuggestion(
        transactionId: targetTx.localId,
        categoryId: 'cat_exp_dining',
        rememberMerchant: true,
      );

      expect(updated.categoryId, 'cat_exp_dining');
      expect(updated.categoryName, '餐饮美食');
      expect(updated.classifySource, 'ai_accepted');
      expect(updated.isCategoryLocked, isTrue);

      // Should no longer appear in unclassified list.
      expect(await suggestionService.loadUnclassifiedTransactions(), isEmpty);

      // Rule persisted in merchant_rules and hits offline for branch 2!
      final ruleRows = await db.query('merchant_rules');
      expect(ruleRows.length, 1);
      final rules = ruleRows.map(MerchantRule.fromDatabaseMap).toList();
      final catRows = await db.query('local_categories');
      final catById = {
        for (final r in catRows)
          r['id'] as String: LocalCategory.fromDatabaseMap(r),
      };

      final offlineHit = ChineseKeywordClassifier.classify(
        nature: 'expense',
        isInternalTransfer: false,
        isRefund: false,
        normalizedMerchant: '青苔手冲馆',
        rawCounterparty: '青苔手冲馆(国贸店)',
        merchantRules: rules,
        categoryById: catById,
      );
      expect(offlineHit.categoryId, 'cat_exp_dining');
      expect(offlineHit.classifySource, 'merchant_rule');

      // Re-importing the same WeChat bill skips and preserves the AI-accepted category!
      final reimportParsed = WechatBillParser.parseWechatBillSync(
        bytes: Uint8List.fromList(utf8.encode(wechatCsv)),
        fileName: 'wechat_unclassified.csv',
      );
      final reimportPreview =
          await importService.buildPreviewFromParsed(parsed: reimportParsed);
      expect(reimportPreview.newCount, 0);
      expect(reimportPreview.skippedDuplicateCount, 1);
      expect(
        reimportPreview.skippedDuplicateItems.single.existingSnapshot?.isProtected,
        isTrue,
      );
      expect(
        reimportPreview.skippedDuplicateItems.single.protectedCategoryName,
        '餐饮美食',
      );
    });

    test('suggestBatch isolates per-group failures while circuit-breaking on 401 and 429', () async {
      await configService.saveConfig(const AiAssistConfig(enabled: true));
      await configService.saveApiKey('sk-mock-key-1234');

      await _insertTestTx(
        db,
        localId: 'g1',
        name: '未知店铺甲',
        merchantName: '未知店铺甲',
      );
      await _insertTestTx(
        db,
        localId: 'g2',
        name: '未知店铺乙',
        merchantName: '未知店铺乙',
      );

      // 1. Group 1 fails (hallucinated category) -> isolated; Group 2 still succeeds.
      var isolationCalls = 0;
      final isolatedClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          isolationCalls++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final userPayload = jsonDecode(
            (body['messages'] as List).last['content'] as String,
          ) as Map<String, dynamic>;
          final merchant = userPayload['merchant'] as String;
          if (merchant == '未知店铺甲') {
            return _utf8JsonResponse({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'category_id': 'cat_nonexistent',
                      'confidence': 0.5,
                      'reason': '无效分类',
                    }),
                  },
                },
              ],
            });
          }
          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'category_id': 'cat_exp_dining',
                    'confidence': 0.9,
                    'reason': '餐饮消费',
                  }),
                },
              },
            ],
          });
        }),
      );

      final isolatedService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: isolatedClient,
      );
      final txs = await isolatedService.loadUnclassifiedTransactions();
      final isolatedRes = await isolatedService.suggestBatch(txs);

      expect(isolationCalls, 2);
      expect(isolatedRes.apiCallCount, 2);
      expect(isolatedRes.suggestions.map((s) => s.transactionId), ['g2']);
      expect(isolatedRes.errorsByTransactionId.keys, ['g1']);
      expect(
        isolatedRes.errorsByTransactionId['g1']?.code,
        AiErrorCode.invalidResponse,
      );

      // 2. 401 circuit breaker stops before calling Group 2.
      var authCalls = 0;
      final authService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(
          httpClient: MockClient((_) async {
            authCalls++;
            return http.Response('{}', 401);
          }),
        ),
      );
      await expectLater(
        authService.suggestBatch(txs),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.unauthorized),
        ),
      );
      expect(authCalls, 1);

      // 3. 429 circuit breaker stops before calling Group 2.
      var rateCalls = 0;
      final rateService = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(
          httpClient: MockClient((_) async {
            rateCalls++;
            return http.Response('{}', 429);
          }),
        ),
      );
      await expectLater(
        rateService.suggestBatch(txs),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.rateLimited),
        ),
      );
      expect(rateCalls, 1);
    });

    test('acceptSuggestion rejects special categories and refund or internal transfer transactions', () async {
      await _insertTestTx(
        db,
        localId: 'tx_normal',
        name: '普通未知消费',
        merchantName: '普通未知消费',
      );
      await _insertTestTx(
        db,
        localId: 'tx_refund_row',
        name: '某商户退款',
        merchantName: '某商户退款',
        isRefund: 1,
      );
      await _insertTestTx(
        db,
        localId: 'tx_transfer_row',
        name: '银行卡转入',
        merchantName: '银行卡转入',
        isInternalTransfer: 1,
      );

      final service = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
      );

      await expectLater(
        service.acceptSuggestion(
          transactionId: 'tx_normal',
          categoryId: LocalCategory.internalTransferCategoryId,
        ),
        throwsStateError,
      );
      await expectLater(
        service.acceptSuggestion(
          transactionId: 'tx_normal',
          categoryId: LocalCategory.refundOffsetCategoryId,
        ),
        throwsStateError,
      );
      await expectLater(
        service.acceptSuggestion(
          transactionId: 'tx_refund_row',
          categoryId: 'cat_exp_dining',
        ),
        throwsStateError,
      );
      await expectLater(
        service.acceptSuggestion(
          transactionId: 'tx_transfer_row',
          categoryId: 'cat_exp_dining',
        ),
        throwsStateError,
      );
    });
  });

  group('AiReceiptScannerService', () {
    test('validates image magic bytes (PNG/JPEG/WEBP) and enforces 4 MB limit', () {
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
      );

      expect(scanner.validateImageBytes(_minimalPngBytes(), 'a.png').valid, isTrue);
      expect(scanner.validateImageBytes(_minimalJpegBytes(), 'b.jpg').valid, isTrue);
      expect(scanner.validateImageBytes(_minimalWebpBytes(), 'c.webp').valid, isTrue);

      // Fake .png extension with plain text bytes must fail magic check.
      final fakePng = scanner.validateImageBytes(
        Uint8List.fromList(utf8.encode('<html>not a png</html>')),
        'fake.png',
      );
      expect(fakePng.valid, isFalse);

      // GIF magic bytes must fail.
      final gifRes = scanner.validateImageBytes(
        Uint8List.fromList(utf8.encode('GIF89a......')),
        'anim.gif',
      );
      expect(gifRes.valid, isFalse);

      // Over 4 MB even with PNG magic header must fail.
      final oversized = Uint8List(AiReceiptScannerService.maxImageBytes + 1);
      oversized.setRange(0, 8, _minimalPngBytes().sublist(0, 8));
      final sizeRes = scanner.validateImageBytes(oversized, 'huge.png');
      expect(sizeRes.valid, isFalse);
    });

    test('analyzeReceiptImage enforces zero-network guard, falls back visionModel->textModel, rejects negative amount, and falls back to ChineseKeywordClassifier on invalid category', () async {
      var calls = 0;
      final disabledClient = AiOpenAiClient(
        httpClient: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      final disabledScanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: disabledClient,
      );

      await expectLater(
        disabledScanner.analyzeReceiptImage(
          bytes: _minimalPngBytes(),
          fileName: 'receipt.png',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.disabled),
        ),
      );
      expect(calls, 0);

      // Enable DeepSeek preset (empty visionModel -> falls back to textModel 'deepseek-chat').
      await configService.saveConfig(
        AiAssistConfig.forPreset(AiProviderPreset.deepseek, enabled: true),
      );
      await configService.saveApiKey('sk-vision-key-1234');

      // Model returns invalid/hallucinated category -> fallback to ChineseKeywordClassifier ('瑞幸咖啡' -> 餐饮美食)
      final fallbackClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['model'], 'deepseek-chat');
          final content = (body['messages'] as List).last['content'] as List;
          final imageUrl = (content[1]['image_url'] as Map)['url'] as String;
          expect(imageUrl, startsWith('data:image/png;base64,'));

          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'occurred_at': '2026-11-22T10:15:30',
                    'direction': 'expense',
                    'amount': '19.80',
                    'merchant_name': '瑞幸咖啡(科技园店)',
                    'product_desc': '生椰拿铁',
                    'category_id': 'cat_nonexistent',
                    'confidence': 0.91,
                    'reason': '咖啡小票',
                    'raw_snippet': '瑞幸咖啡 合计19.80 卡号6222021001009988',
                  }),
                },
              },
            ],
          });
        }),
      );
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: fallbackClient,
      );
      final draft = await scanner.analyzeReceiptImage(
        bytes: _minimalPngBytes(),
        fileName: 'receipt.png',
      );
      expect(draft.amountCents, 1980);
      expect(draft.direction, 'expense');
      expect(draft.suggestedCategoryId, 'cat_exp_dining');
      expect(draft.suggestedCategoryName, '餐饮美食');
      expect(draft.rawSnippet, isNot(contains('6222021001009988')));

      // Negative amount from model must be rejected.
      final negativeClient = AiOpenAiClient(
        httpClient: MockClient((_) async {
          return _utf8JsonResponse({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'occurred_at': '2026-11-22T10:15:30',
                    'direction': 'expense',
                    'amount': '-19.80',
                    'merchant_name': '瑞幸咖啡',
                    'category_id': 'cat_exp_dining',
                  }),
                },
              },
            ],
          });
        }),
      );
      final negScanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: negativeClient,
      );
      await expectLater(
        negScanner.analyzeReceiptImage(
          bytes: _minimalPngBytes(),
          fileName: 'receipt.png',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.invalidResponse),
        ),
      );
    });

    test('commitReceiptDraft generates deterministic external_id, blocks same-day same-amount duplicate unless allowDuplicate=true, and updates CashFlow + merchant_rules', () async {
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
      );

      final draft = AiReceiptDraft(
        occurredAt: DateTime(2026, 11, 22, 10, 15, 30),
        direction: 'expense',
        amountCents: 3850,
        merchantName: '山姆会员店(南山店)',
        productDesc: '烤鸡与水果',
        suggestedCategoryId: 'cat_exp_shopping',
        suggestedCategoryName: '日常购物',
        confidence: 0.95,
        reason: '商超小票',
        rawSnippet: '山姆 38.50',
      );

      final ext1 = AiReceiptScannerService.buildDeterministicExternalId(
        occurredAt: draft.occurredAt,
        direction: draft.direction,
        amountCents: draft.amountCents,
        merchantName: '山姆会员店(南山店)',
      );
      final ext2 = AiReceiptScannerService.buildDeterministicExternalId(
        occurredAt: draft.occurredAt,
        direction: draft.direction,
        amountCents: draft.amountCents,
        merchantName: '山姆会员店(福田店)',
      );
      expect(ext1, startsWith('ai_receipt_'));
      expect(ext1.length, 'ai_receipt_'.length + 20);
      expect(ext1, ext2);

      // 1. First commit succeeds
      final first = await scanner.commitReceiptDraft(
        draft: draft,
        rememberMerchant: true,
      );
      expect(first.committed, isTrue);
      expect(first.isDuplicateConflict, isFalse);
      expect(first.transaction?.source, 'ai_receipt');
      expect(first.transaction?.externalId, ext1);
      expect(first.transaction?.amountCents, 3850);

      // Merchant rule saved
      final rules = await db.query('merchant_rules');
      expect(rules.length, 1);

      // 2. Second commit on same day + same amount is blocked with warning
      final blocked = await scanner.commitReceiptDraft(
        draft: draft,
        rememberMerchant: true,
        allowDuplicate: false,
      );
      expect(blocked.committed, isFalse);
      expect(blocked.isDuplicateConflict, isTrue);
      expect(blocked.duplicateCandidates.length, 1);

      // Verify only 1 transaction exists in DB
      final countBefore = await db.query('transactions');
      expect(countBefore.length, 1);

      // 3. Force confirm allowDuplicate=true commits the second entry cleanly
      final forced = await scanner.commitReceiptDraft(
        draft: draft,
        rememberMerchant: true,
        allowDuplicate: true,
      );
      expect(forced.committed, isTrue);
      expect(forced.transaction?.externalId, isNot(ext1));

      final cashFlow = await LocalCashFlowService(dbHelper: dbHelper)
          .getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
        ),
      );
      expect(cashFlow.netExpenseCents, 7700);
    });

    test('analyzeReceiptImage rejects Unicode minus, accounting parens, invalid currency letters, scrubs category names, and converts UTC timestamps to local', () async {
      await configService.saveConfig(
        AiAssistConfig.forPreset(AiProviderPreset.openai, enabled: true),
      );
      await configService.saveApiKey('sk-vision-key-1234');

      final nowIso = DateTime.now().toIso8601String();
      await db.insert('local_categories', {
        'id': 'cat_exp_pii_custom',
        'parent_id': null,
        'name': '私房菜 13812345678',
        'direction': 'expense',
        'color': '#EB5429',
        'lucide_icon': 'utensils',
        'sort_order': 15,
        'is_builtin': 0,
        'is_archived': 0,
        'server_id': null,
        'created_at': nowIso,
        'updated_at': nowIso,
      });

      for (final badAmount in ['−19.80', '(19.80)', '（19.80）', 'R19.80']) {
        final badScanner = AiReceiptScannerService(
          dbHelper: dbHelper,
          configService: configService,
          openAiClient: AiOpenAiClient(
            httpClient: MockClient((_) async {
              return _utf8JsonResponse({
                'choices': [
                  {
                    'message': {
                      'content': jsonEncode({
                        'occurred_at': '2026-11-22T10:15:30',
                        'direction': 'expense',
                        'amount': badAmount,
                        'merchant_name': '瑞幸咖啡',
                        'category_id': 'cat_exp_dining',
                      }),
                    },
                  },
                ],
              });
            }),
          ),
        );
        await expectLater(
          badScanner.analyzeReceiptImage(
            bytes: _minimalPngBytes(),
            fileName: 'receipt.png',
          ),
          throwsA(
            isA<AiAssistException>()
                .having((e) => e.code, 'code', AiErrorCode.invalidResponse),
          ),
        );
      }

      String? capturedPromptText;
      final goodScanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(
          httpClient: MockClient((request) async {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            final content = (body['messages'] as List).last['content'] as List;
            capturedPromptText = content[0]['text'] as String;
            return _utf8JsonResponse({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'occurred_at': '2026-11-22T18:30:00Z',
                      'direction': 'expense',
                      'amount': 'RMB 19.80',
                      'merchant_name': '瑞幸咖啡',
                      'category_id': 'cat_exp_dining',
                    }),
                  },
                },
              ],
            });
          }),
        ),
      );
      final draft = await goodScanner.analyzeReceiptImage(
        bytes: _minimalPngBytes(),
        fileName: 'receipt.png',
      );
      expect(capturedPromptText, isNotNull);
      expect(capturedPromptText, isNot(contains('13812345678')));
      expect(capturedPromptText, contains('私房菜'));
      expect(draft.amountCents, 1980);
      expect(draft.occurredAt.isUtc, isFalse);
      expect(
        draft.occurredAt,
        DateTime.parse('2026-11-22T18:30:00Z').toLocal(),
      );
    });

    test('commitReceiptDraft catches exact fingerprint collisions on excluded, refund, or transfer rows without UNIQUE crash', () async {
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
      );

      final draft = AiReceiptDraft(
        occurredAt: DateTime(2026, 11, 22, 10, 15, 30),
        direction: 'expense',
        amountCents: 4200,
        merchantName: '永旺超市(南山店)',
        productDesc: '日用品',
        suggestedCategoryId: 'cat_exp_shopping',
        suggestedCategoryName: '日常购物',
        confidence: 0.9,
        reason: '商超小票',
        rawSnippet: '永旺 42.00',
      );

      final first = await scanner.commitReceiptDraft(draft: draft);
      expect(first.committed, isTrue);
      final firstId = first.transaction!.localId;
      final baseExtId = first.transaction!.externalId!;

      // Mark the existing row excluded = 1 (normally skipped by same-day query).
      await db.update(
        'transactions',
        {'excluded': 1},
        where: 'local_id = ?',
        whereArgs: [firstId],
      );

      // Re-committing with allowDuplicate: false must report duplicate conflict
      // instead of crashing with SQLite UNIQUE constraint failed.
      final conflict = await scanner.commitReceiptDraft(
        draft: draft,
        allowDuplicate: false,
      );
      expect(conflict.committed, isFalse);
      expect(conflict.isDuplicateConflict, isTrue);
      expect(conflict.duplicateCandidates.map((c) => c.localId), [firstId]);

      // Same check when marked is_refund = 1.
      await db.update(
        'transactions',
        {'excluded': 0, 'is_refund': 1},
        where: 'local_id = ?',
        whereArgs: [firstId],
      );
      final refundConflict = await scanner.commitReceiptDraft(
        draft: draft,
        allowDuplicate: false,
      );
      expect(refundConflict.committed, isFalse);
      expect(refundConflict.isDuplicateConflict, isTrue);

      // Confirming allowDuplicate: true creates a suffixed entry cleanly.
      final forced = await scanner.commitReceiptDraft(
        draft: draft,
        allowDuplicate: true,
      );
      expect(forced.committed, isTrue);
      expect(forced.transaction?.externalId, '${baseExtId}_2');
    });
  });
}
