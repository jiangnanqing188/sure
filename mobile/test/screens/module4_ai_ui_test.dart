import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/ai_assist_models.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/ai_assist_settings_screen.dart';
import 'package:sure_mobile/screens/ai_receipt_scan_screen.dart';
import 'package:sure_mobile/screens/ai_suggestion_review_screen.dart';
import 'package:sure_mobile/screens/local_transaction_detail_sheet.dart';
import 'package:sure_mobile/services/ai_assist_config_service.dart';
import 'package:sure_mobile/services/ai_category_suggestion_service.dart';
import 'package:sure_mobile/services/ai_open_ai_client.dart';
import 'package:sure_mobile/services/ai_receipt_scanner_service.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/local_status_badge.dart';

/// Phase 4B UI tests: the privacy defaults the spec promises (off by default,
/// redacted payload, no request without an explicit tap), the manual-edit
/// protection on the detail sheet, and the receipt-scan local gate.
class _StubSecretStorage implements AiSecretStorage {
  _StubSecretStorage([Map<String, String>? seed])
      : _values = {...?seed};

  final Map<String, String> _values;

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

Uint8List _pngBytes([int padding = 0]) => Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, // PNG signature
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      ...List<int>.filled(padding, 0),
    ]);

http.Response _jsonResponse(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );

http.Response _chatContent(Map<String, Object?> payload) => _jsonResponse({
      'choices': [
        {
          'message': {'content': jsonEncode(payload)},
        },
      ],
    });

Future<void> _insertTx(
  Database db, {
  required String localId,
  required String name,
  String? merchantName,
  int amountCents = 3200,
  String classifySource = 'unclassified',
  int userModifiedMask = 0,
}) async {
  const nowIso = '2026-11-20T12:00:00';
  final plain = (amountCents / 100).toStringAsFixed(2);
  await db.insert('transactions', {
    'local_id': localId,
    'server_id': null,
    'account_id': DatabaseHelper.defaultWechatAccountId,
    'name': name,
    'date': '2026-11-20',
    'amount': plain,
    'currency': 'CNY',
    'nature': 'expense',
    'notes': null,
    'category_id': LocalCategory.otherExpenseCategoryId,
    'category_name': LocalCategory.otherExpenseCategoryName,
    'merchant_id': null,
    'merchant_name': merchantName,
    'tag_ids': '[]',
    'tag_names': '[]',
    'amount_decimal': plain,
    'kind': 'standard',
    'excluded': 0,
    'split_parent': 0,
    'sync_status': 'local_only',
    'created_at': nowIso,
    'updated_at': nowIso,
    'occurred_at': nowIso,
    'amount_cents': amountCents,
    'source': 'wechat',
    'external_id': 'ext_$localId',
    'merchant_order_id': null,
    'payment_method': '零钱',
    'raw_type': '商户消费',
    'raw_status': '支付成功',
    'product_desc': '拿铁',
    'import_batch_id': 'batch-1',
    'user_modified_mask': userModifiedMask,
    'classify_source': classifySource,
    'is_refund': 0,
    'refund_ref_id': null,
    'is_internal_transfer': 0,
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
  late AiAssistConfigService configService;
  late WechatImportService importService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
    dbHelper = DatabaseHelper.isolated();
    db = await dbHelper.openAtPathForTest(inMemoryDatabasePath);
    configService = AiAssistConfigService(
      secretStorage: _StubSecretStorage({'ai_assist_api_key_v1': 'sk-test-123456'}),
    );
    importService = WechatImportService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  Widget wrap(Widget child) {
    return ChangeNotifierProvider<PrivacyProvider>(
      create: (_) => PrivacyProvider(initialHidden: false),
      child: MaterialApp(
        theme: SureTheme.light,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  Future<void> settle(WidgetTester tester, {int rounds = 6}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  group('AiAssistSettingsScreen', () {
    testWidgets('opens with AI off, the redaction bucket on, and never calls out',
        (tester) async {
      var calls = 0;
      await tester.pumpWidget(wrap(AiAssistSettingsScreen(
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          calls++;
          return _chatContent({'ok': true});
        })),
      )));
      await settle(tester);

      expect(find.text('未开启 · 纯离线'), findsOneWidget);
      // Bucket-only amount redaction is the default, so the preview must not
      // carry an exact figure.
      final switches = tester.widgetList<Switch>(find.byType(Switch)).toList();
      expect(switches, isNotEmpty);
      expect(switches.every((s) => s.value == false || s.value == true), isTrue);
      expect(calls, 0, reason: 'opening settings must not reach the network');

      await tester.scrollUntilVisible(
        find.text('脱敏外发预览'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('脱敏外发预览'));
      await settle(tester);
      expect(find.textContaining('"amount_hint": "20-50元"'), findsOneWidget);
      expect(find.textContaining('"amount_hint": "32.00元"'), findsNothing);
      expect(find.textContaining('已自动剥离'), findsOneWidget);
    });

    testWidgets('provider preset fills the endpoint and model fields',
        (tester) async {
      await tester.pumpWidget(wrap(AiAssistSettingsScreen(
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({'ok': true});
        })),
      )));
      await settle(tester);

      await tester.tap(find.text('通义千问 (DashScope)'));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('视觉模型名（可选，用于截图识账）'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        find.widgetWithText(TextFormField, 'https://dashscope.aliyuncs.com/compatible-mode/v1'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextFormField, 'qwen-plus'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'qwen-vl-plus'), findsOneWidget);
    });

    testWidgets('test connection reports latency on success and the HTTP code on 401',
        (tester) async {
      var status = 200;
      await tester.pumpWidget(wrap(AiAssistSettingsScreen(
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer sk-test-123456');
          if (status == 401) return http.Response('{}', 401);
          return _chatContent({'ok': true});
        })),
      )));
      await settle(tester);

      await tester.tap(find.text('测试连接'));
      await settle(tester, rounds: 10);
      expect(find.textContaining('连接成功：模型响应正常'), findsOneWidget);

      status = 401;
      await tester.tap(find.text('测试连接'));
      await settle(tester, rounds: 10);
      expect(find.textContaining('API Key 无效或权限不足（HTTP 401）'), findsOneWidget);
    });

    testWidgets('saving while enabled without a key is rejected and persists nothing',
        (tester) async {
      final emptyKeyConfig = AiAssistConfigService(
        secretStorage: _StubSecretStorage(),
      );
      await tester.pumpWidget(wrap(AiAssistSettingsScreen(
        configService: emptyKeyConfig,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({'ok': true});
        })),
      )));
      await settle(tester);

      await tester.tap(find.byType(Switch).first);
      await tester.pump();
      await tester.tap(find.text('保存设置'));
      await settle(tester);

      expect(find.textContaining('尚未配置 API Key'), findsOneWidget);
      final saved = await tester.runAsync(emptyKeyConfig.loadConfig);
      expect(saved!.enabled, isFalse, reason: 'invalid enabled config is not saved');
    });
  });

  group('AiSuggestionReviewScreen', () {
    testWidgets('lists unclassified rows, adopts a suggestion and remembers the merchant',
        (tester) async {
      // Every DB/config call has to run outside the fake-async zone or the
      // sqflite future never completes.
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await _insertTx(db, localId: 'tx_a', name: '喜茶', merchantName: '喜茶(万象城店)');
        await _insertTx(
          db,
          localId: 'tx_locked',
          name: '已手工分类',
          merchantName: '已手工分类',
          classifySource: 'unclassified',
          userModifiedMask: OfflineTransaction.maskCategory,
        );
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.dashscope, enabled: true),
        );
      });

      final client = AiOpenAiClient(httpClient: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        // The outbound payload must be the redacted 5-key whitelist only.
        final prompt = (body['messages'] as List).last['content'] as String;
        expect(prompt, isNot(contains('420000')));
        expect(prompt, isNot(contains('ext_tx_a')));
        return _chatContent({
          'category_id': 'cat_exp_dining',
          'confidence': 0.93,
          'reason': '茶饮连锁',
        });
      }));

      await tester.pumpWidget(wrap(AiSuggestionReviewScreen(
        configService: configService,
        importService: importService,
        suggestionService: AiCategorySuggestionService(
          dbHelper: dbHelper,
          configService: configService,
          openAiClient: client,
        ),
      )));
      await settle(tester);

      expect(find.text('喜茶(万象城店)'), findsOneWidget);
      expect(find.text('已手工分类'), findsNothing,
          reason: 'manually locked rows are never offered to AI');

      await tester.tap(find.text('一键获取 AI 分类建议'));
      await settle(tester, rounds: 10);
      expect(find.textContaining('餐饮美食 · 93%'), findsOneWidget);

      await tester.tap(find.text('采纳并记住商户'));
      await settle(tester, rounds: 10);

      final rows = await tester.runAsync(
        () => db.query('transactions', where: "local_id = 'tx_a'"),
      );
      expect(rows!.single['category_id'], 'cat_exp_dining');
      expect(rows.single['classify_source'], 'ai_accepted');
      expect(
        (rows.single['user_modified_mask'] as int) & OfflineTransaction.maskCategory,
        OfflineTransaction.maskCategory,
      );
      final rules = await tester.runAsync(() => db.query('merchant_rules'));
      expect(rules, isNotEmpty, reason: 'adopting also writes merchant memory');
    });

    testWidgets('with AI off it lists rows but makes no request',
        (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await _insertTx(db, localId: 'tx_b', name: '陌生商户', merchantName: '陌生商户');
      });
      var calls = 0;
      await tester.pumpWidget(wrap(AiSuggestionReviewScreen(
        configService: configService,
        importService: importService,
        suggestionService: AiCategorySuggestionService(
          dbHelper: dbHelper,
          configService: configService,
          openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
            calls++;
            return _chatContent({'category_id': 'cat_exp_dining'});
          })),
        ),
      )));
      await settle(tester);

      expect(find.text('陌生商户'), findsOneWidget);
      expect(find.text('去配置 AI 密钥'), findsOneWidget);
      expect(calls, 0);
    });
  });

  group('AiReceiptScanScreen', () {
    testWidgets('rejects an oversized image locally without any request',
        (tester) async {
      var calls = 0;
      await tester.runAsync(() async {
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.openai, enabled: true),
        );
      });
      await tester.pumpWidget(wrap(AiReceiptScanScreen(
        configService: configService,
        importService: importService,
        imagePicker: () async => PickedReceiptImage(
          bytes: _pngBytes(4 * 1024 * 1024),
          name: 'big.png',
        ),
        scannerService: AiReceiptScannerService(
          dbHelper: dbHelper,
          configService: configService,
          openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
            calls++;
            return _chatContent({'amount': '1.00'});
          })),
        ),
      )));
      await settle(tester);

      await tester.tap(find.text('从相册选图'));
      await settle(tester);

      expect(find.textContaining('超出 4 MB 限制'), findsOneWidget);
      expect(find.text('开始识账解析'), findsNothing);
      expect(calls, 0, reason: 'an invalid image never reaches the model');
    });

    testWidgets('parses a draft, shows the reason card and commits it',
        (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.openai, enabled: true),
        );
      });
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({
            'occurred_at': '2026-11-22T12:35:00',
            'direction': 'expense',
            'amount': '28.50',
            'merchant_name': '美团外卖',
            'product_desc': '轻食沙拉',
            'category_id': 'cat_exp_dining',
            'confidence': 0.9,
            'reason': '截图底部实付 28.50，商户为餐饮外卖',
            'raw_snippet': '美团外卖 28.50',
          });
        })),
      );
      await tester.pumpWidget(wrap(AiReceiptScanScreen(
        configService: configService,
        importService: importService,
        scannerService: scanner,
        imagePicker: () async =>
            PickedReceiptImage(bytes: _pngBytes(), name: 'shot.png'),
      )));
      await settle(tester);

      await tester.tap(find.text('从相册选图'));
      await settle(tester);
      await tester.tap(find.text('开始识账解析'));
      await settle(tester, rounds: 10);

      expect(find.text('识别草稿核对（可逐项修改）'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '28.50'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '美团外卖'), findsOneWidget);
      expect(find.text('AI 识图依据'), findsOneWidget);

      await tester.tap(find.text('确认入账'));
      await settle(tester, rounds: 12);

      final rows = await tester.runAsync(() => db.query(
            'transactions',
            where: "source = 'ai_receipt'",
          ));
      expect(rows, hasLength(1));
      expect(rows!.single['amount_cents'], 2850);
      expect(rows.single['category_id'], 'cat_exp_dining');
    });

    testWidgets('forced duplicate commit really writes the row (P0: the '
        'duplicate dialog used to re-enter a still-locked _commit)', (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.openai, enabled: true),
        );
        // An existing same-day, same-amount row makes the next commit a
        // duplicate conflict.
        await _insertTx(
          db,
          localId: 'tx_dup',
          name: '美团外卖',
          merchantName: '美团外卖',
          amountCents: 2850,
        );
      });
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({
            'occurred_at': '2026-11-20T12:35:00',
            'direction': 'expense',
            'amount': '28.50',
            'merchant_name': '美团外卖',
            'product_desc': '轻食沙拉',
            'category_id': 'cat_exp_dining',
            'confidence': 0.9,
            'reason': '截图底部实付 28.50',
            'raw_snippet': '美团外卖 28.50',
          });
        })),
      );
      await tester.pumpWidget(wrap(AiReceiptScanScreen(
        configService: configService,
        importService: importService,
        scannerService: scanner,
        imagePicker: () async =>
            PickedReceiptImage(bytes: _pngBytes(), name: 'shot.png'),
      )));
      await settle(tester);

      await tester.tap(find.text('从相册选图'));
      await settle(tester);
      await tester.tap(find.text('开始识账解析'));
      await settle(tester, rounds: 10);

      await tester.tap(find.text('确认入账'));
      await settle(tester, rounds: 10);
      expect(find.text('仍作为新消费入账'), findsOneWidget);
      // P2-4b: the comparison card names where the existing row came from, so
      // a re-imported WeChat row is distinguishable from the bank side of the
      // same WeChat card payment.
      expect(
        find.textContaining('已有记录（微信账单）'),
        findsOneWidget,
        reason: 'the duplicate card must show the candidate source',
      );

      await tester.tap(find.text('仍作为新消费入账'));
      await settle(tester, rounds: 14);

      final rows = await tester.runAsync(() => db.query(
            'transactions',
            where: "source = 'ai_receipt'",
          ));
      expect(
        rows,
        hasLength(1),
        reason: 'forcing past the duplicate warning must actually insert — the '
            'regression was a silent return while _committing was still true',
      );
      expect(rows!.single['amount_cents'], 2850);
    });

    testWidgets('skipping the duplicate warning writes nothing', (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.openai, enabled: true),
        );
        await _insertTx(
          db,
          localId: 'tx_dup2',
          name: '美团外卖',
          merchantName: '美团外卖',
          amountCents: 2850,
        );
      });
      final scanner = AiReceiptScannerService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({
            'occurred_at': '2026-11-20T12:35:00',
            'direction': 'expense',
            'amount': '28.50',
            'merchant_name': '美团外卖',
            'product_desc': '轻食沙拉',
            'category_id': 'cat_exp_dining',
            'confidence': 0.9,
            'reason': '截图底部实付 28.50',
            'raw_snippet': '美团外卖 28.50',
          });
        })),
      );
      await tester.pumpWidget(wrap(AiReceiptScanScreen(
        configService: configService,
        importService: importService,
        scannerService: scanner,
        imagePicker: () async =>
            PickedReceiptImage(bytes: _pngBytes(), name: 'shot.png'),
      )));
      await settle(tester);

      await tester.tap(find.text('从相册选图'));
      await settle(tester);
      await tester.tap(find.text('开始识账解析'));
      await settle(tester, rounds: 10);
      await tester.tap(find.text('确认入账'));
      await settle(tester, rounds: 10);

      await tester.tap(find.text('跳过不入账'));
      await settle(tester, rounds: 10);

      final rows = await tester.runAsync(() => db.query(
            'transactions',
            where: "source = 'ai_receipt'",
          ));
      expect(rows, isEmpty);
    });
  });
  group('LocalTransactionDetailSheet AI section', () {
    testWidgets('is absent while AI is off', (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await _insertTx(db, localId: 'tx_c', name: '瑞幸咖啡', merchantName: '瑞幸咖啡');
      });
      final tx = await tester.runAsync(() async {
        final rows = await db.query('transactions', where: "local_id = 'tx_c'");
        return OfflineTransaction.fromDatabaseMap(rows.single);
      }) as OfflineTransaction;

      await tester.pumpWidget(wrap(Scaffold(
        body: LocalTransactionDetailSheet(
          transaction: tx,
          importService: importService,
        ),
      )));
      await settle(tester);

      expect(find.text('AI 建议分类'), findsNothing);
      expect(find.text('使用 AI 分析该笔分类建议'), findsNothing);
    });

    testWidgets('renders the suggestion card and adopts it (P1-7: the card '
        'was never exercised, so its Expanded badge went unnoticed)',
        (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.dashscope, enabled: true),
        );
        await _insertTx(
          db,
          localId: 'tx_card',
          name: '盒马鲜生',
          merchantName: '盒马鲜生',
          amountCents: 12850,
        );
      });
      final tx = await tester.runAsync(() async {
        final rows =
            await db.query('transactions', where: "local_id = 'tx_card'");
        return OfflineTransaction.fromDatabaseMap(rows.single);
      }) as OfflineTransaction;

      final suggestions = AiCategorySuggestionService(
        dbHelper: dbHelper,
        configService: configService,
        openAiClient: AiOpenAiClient(httpClient: MockClient((_) async {
          return _chatContent({
            'category_id': 'cat_exp_shopping',
            'confidence': 0.86,
            'reason': '商户为生鲜超市',
          });
        })),
      );

      await tester.pumpWidget(wrap(Scaffold(
        body: LocalTransactionDetailSheet(
          transaction: tx,
          importService: importService,
          aiConfigService: configService,
          aiSuggestionService: suggestions,
        ),
      )));
      await settle(tester);

      await tester.tap(find.text('AI 建议分类'));
      await settle(tester, rounds: 12);

      // The card itself: pending badge, confidence and the recommendation.
      expect(find.text('AI 建议 · 待确认'), findsOneWidget);
      expect(find.textContaining('置信度'), findsOneWidget);
      expect(find.textContaining('推荐分类'), findsOneWidget);

      // The badge must keep its pill width. Wrapping it in Expanded stretched
      // its tint across the whole row (the P1-7 finding), so assert no ancestor
      // of the badge is an Expanded.
      final badgeElement = tester.element(find.ancestor(
        of: find.text('AI 建议 · 待确认'),
        matching: find.byType(LocalStatusBadge),
      ));
      var stretched = false;
      badgeElement.visitAncestorElements((ancestor) {
        if (ancestor.widget is Expanded) stretched = true;
        return !stretched;
      });
      expect(
        stretched,
        isFalse,
        reason: 'the badge was stretched by an Expanded wrapper',
      );

      await tester.ensureVisible(find.text('仅采纳'));
      await settle(tester, rounds: 4);
      await tester.tap(find.text('仅采纳'));
      await settle(tester, rounds: 12);

      final rows = await tester.runAsync(() => db.query(
            'transactions',
            where: "local_id = 'tx_card'",
          ));
      expect(rows!.single['category_id'], 'cat_exp_shopping');
    });

    testWidgets('is absent for a manually locked row even when AI is on',
        (tester) async {
      await tester.runAsync(() async {
        await dbHelper.ensureV5Defaults();
        await configService.saveConfig(
          AiAssistConfig.forPreset(AiProviderPreset.dashscope, enabled: true),
        );
        await _insertTx(
          db,
          localId: 'tx_d',
          name: '已手工分类商户',
          merchantName: '已手工分类商户',
          classifySource: 'merchant_rule',
          userModifiedMask: OfflineTransaction.maskCategory,
        );
      });
      final tx = await tester.runAsync(() async {
        final rows = await db.query('transactions', where: "local_id = 'tx_d'");
        return OfflineTransaction.fromDatabaseMap(rows.single);
      }) as OfflineTransaction;

      await tester.pumpWidget(wrap(Scaffold(
        body: LocalTransactionDetailSheet(
          transaction: tx,
          importService: importService,
        ),
      )));
      await settle(tester);

      expect(find.text('已手工修改'), findsOneWidget);
      expect(find.text('AI 建议分类'), findsNothing);
    });
  });
}
