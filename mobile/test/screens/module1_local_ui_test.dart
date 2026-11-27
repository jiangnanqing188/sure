import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/local_cash_flow_screen.dart';
import 'package:sure_mobile/screens/local_mode_entry_screen.dart';
import 'package:sure_mobile/screens/local_transaction_detail_sheet.dart';
import 'package:sure_mobile/screens/wechat_import_preview_screen.dart';
import 'package:sure_mobile/screens/wechat_import_screen.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

/// Module 1 UI tests: real engine, isolated SQLite file, assertions on what the
/// design spec promises on screen (four preview chips, the revert dialog, the
/// refund-floored expense figure, the merchant-memory hint).
const String _csv =
    '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
    '2026-11-26 08:42:19,商户消费,瑞幸咖啡(科技园店),生椰拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465194101,/,/\r\n'
    '2026-11-26 14:15:00,商户消费,瑞幸咖啡(科技园店),生椰拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465194102,/,/\r\n'
    '2026-11-25 19:05:00,商户消费,美团外卖,午餐,支出,¥36.00,零钱,支付成功,4200002381920192837465194103,/,/\r\n'
    '2026-11-24 10:05:00,商户消费,测试订单,零元活动,支出,¥0.00,零钱,支付成功,4200002381920192837465194104,/,/\r\n'
    '2026-11-23 09:00:00,转账,零钱提现,提现到银行卡,/,¥500.00,零钱,提现已到账,4200002381920192837465194105,/,/\r\n'
    '2026-11-20 19:05:00,商户消费,淘宝平台商户,退货,收入,¥59.00,零钱,已全额退款,4200002381920192837465194106,/,/\r\n'
    '2026-11-12 18:01:22,商户转账,张三,红包,/,--,零钱,已存入零钱,4200002381920192837465194107,/,/\r\n';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late WechatImportService service;
  late LocalCashFlowService cashFlow;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('m1_ui_');
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(
      p.join(tempDir.path, 'm1.db'),
      factory: databaseFactoryFfi,
    );
    service = WechatImportService(dbHelper: dbHelper);
    cashFlow = LocalCashFlowService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Widget wrap(Widget child) {
    return ChangeNotifierProvider<PrivacyProvider>(
      // Local mode shows amounts by default, matching the entry-screen spec.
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

  /// Lets real I/O (sqflite on its own thread) finish between frames.
  Future<void> settle(WidgetTester tester, {int rounds = 8}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('entry screen offers local mode first and enters it',
      (tester) async {
    var entered = false;
    var initialized = false;
    await tester.pumpWidget(wrap(LocalModeEntryScreen(
      onEnterLocalMode: () => entered = true,
      onConnectServer: () {},
      initialize: () async {
        initialized = true;
        await dbHelper.ensureV5Defaults();
      },
    )));

    expect(find.text('本机独立记账'), findsOneWidget);
    expect(find.text('推荐'), findsOneWidget);
    expect(find.text('立即进入本机记账'), findsOneWidget);

    await tester.tap(find.text('立即进入本机记账'));
    await settle(tester);

    expect(initialized, isTrue, reason: 'local mode seeds its defaults');
    expect(entered, isTrue);

    final categories = await tester.runAsync(service.getLocalCategories);
    expect(categories, isNotEmpty, reason: '20 Chinese categories are seeded');
  });

  testWidgets('import screen lists batches and reverts after confirmation',
      (tester) async {
    final preview = await tester.runAsync(
      () => service.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(_csv)),
        fileName: 'wechat.csv',
      ),
    );
    await tester.runAsync(() => service.commitImportBatch(preview!));

    await tester.pumpWidget(wrap(WechatImportScreen(importService: service)));
    await settle(tester);

    // The receipt-scan card now sits above the history group, so the batch row
    // starts below the fold on the 800x600 test surface.
    await tester.scrollUntilVisible(
      find.text('wechat.csv'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('wechat.csv'), findsOneWidget);

    await tester.tap(find.text('撤销'));
    await settle(tester);

    expect(find.text('撤销这次导入？'), findsOneWidget);
    // Nothing was manually edited, so the plain body must not mention edits.
    expect(find.textContaining('笔您已手工修改过的记录'), findsNothing);

    await tester.tap(find.text('确认撤销本批'));
    await settle(tester, rounds: 12);

    final batches = await tester.runAsync(service.getImportBatches);
    expect(batches!.first.isReverted, isTrue);
    final remaining = await tester.runAsync(dbHelper.getTransactions);
    expect(remaining, isEmpty, reason: 'revert deletes exactly this batch');
  });

  testWidgets('preview shows four filters; zero-amount rows land in '
      '跳过/忽略 and never in 异常', (tester) async {
    final preview = await tester.runAsync(
      () => service.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(_csv)),
        fileName: 'wechat.csv',
      ),
    );

    await tester.pumpWidget(wrap(WechatImportPreviewScreen(
      preview: preview!,
      importService: service,
    )));
    await settle(tester);

    expect(find.text('新增 (${preview.newCount})'), findsOneWidget);
    expect(
      find.text('跳过/忽略 (${preview.skippedOrIgnoredCount})'),
      findsOneWidget,
    );
    expect(find.text('退款 (${preview.refundCount})'), findsOneWidget);
    expect(find.text('异常 (${preview.errorCount})'), findsOneWidget);

    expect(preview.skippedZeroCount, 1);
    expect(preview.errorCount, 1);
    expect(preview.skippedOrIgnoredCount, preview.skippedDuplicateCount + 1);

    await tester.tap(find.text('跳过/忽略 (${preview.skippedOrIgnoredCount})'));
    await settle(tester);
    expect(find.text('忽略（零元交易）'), findsWidgets);

    await tester.tap(find.text('异常 (${preview.errorCount})'));
    await settle(tester);
    expect(find.textContaining('第 '), findsWidgets);
  });

  testWidgets('preview writes nothing until the confirm button is pressed',
      (tester) async {
    final preview = await tester.runAsync(
      () => service.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(_csv)),
        fileName: 'wechat.csv',
      ),
    );
    await tester.pumpWidget(wrap(WechatImportPreviewScreen(
      preview: preview!,
      importService: service,
    )));
    await settle(tester);

    expect(await tester.runAsync(dbHelper.getTransactions), isEmpty);

    await tester.tap(find.text('确认入账（${preview.commitCount} 笔）'));
    await settle(tester, rounds: 14);

    final rows = await tester.runAsync(dbHelper.getTransactions);
    expect(rows!.length, preview.commitCount);
  });

  testWidgets('overview floors total expense at ¥0.00 when refunds exceed '
      'spending and shows the excess-refund notice', (tester) async {
    const refundHeavy =
        '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
        '2026-11-02 10:00:00,商户消费,便利店,水,支出,¥10.00,零钱,支付成功,4200002381920192837465194201,/,/\r\n'
        '2026-11-05 10:00:00,商户消费,淘宝平台商户,退货,收入,¥30.00,零钱,已全额退款,4200002381920192837465194202,/,/\r\n';
    final preview = await tester.runAsync(
      () => service.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(refundHeavy)),
        fileName: 'refund.csv',
      ),
    );
    await tester.runAsync(() => service.commitImportBatch(preview!));

    await tester.pumpWidget(wrap(LocalCashFlowScreen(
      initialMonth: DateTime(2026, 11),
      cashFlowService: cashFlow,
    )));
    await settle(tester, rounds: 12);

    expect(find.text('2026年11月'), findsOneWidget);
    expect(find.text('¥0.00'), findsWidgets);
    expect(find.text('-¥0.00'), findsNothing);
    expect(find.textContaining('本期退款超额净回流'), findsOneWidget);
  });

  testWidgets('detail sheet defaults to remembering the merchant and shows the '
      'normalized name', (tester) async {
    final preview = await tester.runAsync(
      () => service.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(_csv)),
        fileName: 'wechat.csv',
      ),
    );
    await tester.runAsync(() => service.commitImportBatch(preview!));
    final rows = await tester.runAsync(dbHelper.getTransactions);
    final tx = OfflineTransaction.fromDatabaseMap(
      rows!.firstWhere(
        (r) => ((r['merchant_name'] as String?) ?? '').contains('瑞幸咖啡'),
      ),
    );

    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showLocalTransactionDetailSheet(
            context,
            transaction: tx,
            importService: service,
          ),
          child: const Text('open'),
        ),
      ),
    )));
    await tester.tap(find.text('open'));
    await settle(tester, rounds: 12);

    expect(find.text('账单明细与分类'), findsOneWidget);

    // The remember card sits below the category picker, past the first fold.
    final sheetList = find.descendant(
      of: find.byType(LocalTransactionDetailSheet),
      matching: find.byType(Scrollable),
    );
    await tester.dragUntilVisible(
      find.text('记住该商户，以后自动归为此类'),
      sheetList.first,
      const Offset(0, -120),
    );
    await settle(tester);

    expect(find.text('记住该商户，以后自动归为此类'), findsOneWidget);
    expect(find.textContaining('「瑞幸咖啡」'), findsOneWidget);
    expect(find.textContaining('瑞幸咖啡（科技园店）'), findsNothing);

    final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
    expect(checkbox.value, isTrue, reason: 'remember is on by default');

    await tester.tap(find.text('保存分类修改'));
    await settle(tester, rounds: 14);

    final rules = await tester.runAsync(service.getMerchantRules);
    expect(rules!.map((r) => r.normalizedMerchant), contains('瑞幸咖啡'));
  });
}
