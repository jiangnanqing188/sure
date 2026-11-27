import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/models/auto_capture_models.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/screens/auto_capture_screen.dart';
import 'package:sure_mobile/services/android_auto_capture_service.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/notification_transaction_parser.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('NotificationTransactionParser', () {
    test('parses WeChat Pay expense, income, refund, and ignores chats/OTPs', () {
      final ts = DateTime(2026, 11, 20, 9, 15, 30).millisecondsSinceEpoch;

      final expense = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'n1',
          packageName: 'com.tencent.mm',
          appLabel: '微信',
          title: '微信支付',
          text: '微信支付凭证：已支付¥32.50，收款方：瑞幸咖啡(中关村店)',
          postTimeMs: ts,
        ),
      );
      expect(expense, isNotNull);
      expect(expense!.source, 'wechat_notify');
      expect(expense.amountCents, 3250);
      expect(expense.nature, 'expense');
      expect(expense.isRefund, isFalse);
      expect(expense.normalizedMerchant, '瑞幸咖啡');

      final income = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'n2',
          packageName: 'com.tencent.mm',
          appLabel: '微信',
          title: '微信支付',
          text: '微信支付收款：收款到账¥200.00',
          postTimeMs: ts,
        ),
      );
      expect(income, isNotNull);
      expect(income!.nature, 'income');
      expect(income.amountCents, 20000);
      expect(income.isRefund, isFalse);

      final refund = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'n3',
          packageName: 'com.tencent.mm',
          appLabel: '微信',
          title: '微信支付',
          text: '微信支付退款通知：退款到账¥59.00',
          postTimeMs: ts,
        ),
      );
      expect(refund, isNotNull);
      expect(refund!.isRefund, isTrue);
      expect(refund.amountCents, 5900);

      // Ordinary WeChat chat mentioning money must NEVER be captured.
      final chat = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'n4',
          packageName: 'com.tencent.mm',
          appLabel: '微信',
          title: '张三',
          text: '午饭花了¥38.00，晚上转你',
          postTimeMs: ts,
        ),
      );
      expect(chat, isNull);

      // Bank OTP must be ignored.
      final otp = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'n5',
          packageName: 'com.android.mms',
          appLabel: '短信',
          title: '95555',
          text: '【招商银行】验证码123456，您正在支付人民币50.00元',
          postTimeMs: ts,
        ),
      );
      expect(otp, isNull);
    });

    test('parses CN bank SMS/push and ignores trailing account balance', () {
      final ts = DateTime(2026, 11, 20, 12, 30, 0).millisecondsSinceEpoch;
      final parsed = NotificationTransactionParser.parse(
        CapturedNotificationRaw(
          id: 'b1',
          packageName: 'com.android.mms',
          appLabel: '短信',
          title: '95555',
          text: '【招商银行】您尾号1234的储蓄卡11月20日12:30在财付通-星巴克消费人民币42.00元，当前余额18,950.00元。',
          postTimeMs: ts,
        ),
      );
      expect(parsed, isNotNull);
      expect(parsed!.source, 'bank_notify');
      expect(parsed.accountId, 'local_bank_cmb_1234');
      expect(parsed.accountName, '招商银行(1234)');
      expect(parsed.amountCents, 4200);
      expect(parsed.nature, 'expense');
      expect(parsed.normalizedMerchant, '星巴克');
    });
  });

  group('AndroidAutoCaptureService SQLite ingestion & formal bill alignment', () {
    late DatabaseHelper dbHelper;
    late AndroidAutoCaptureService captureService;
    late WechatImportService importService;

    setUp(() async {
      dbHelper = DatabaseHelper.isolated();
      await dbHelper.openAtPathForTest(inMemoryDatabasePath);
      captureService = AndroidAutoCaptureService(dbHelper: dbHelper);
      importService = WechatImportService(dbHelper: dbHelper);
    });

    tearDown(() async {
      await dbHelper.close();
    });

    test('dedups repeated notifications and upgrades notify row in-place on formal import while preserving user_modified_mask', () async {
      final notifyTime = DateTime(2026, 11, 20, 9, 15, 20);
      final raw = CapturedNotificationRaw(
        id: 'n1',
        packageName: 'com.tencent.mm',
        appLabel: '微信',
        title: '微信支付',
        text: '微信支付凭证：已支付¥18.90，收款方：瑞幸咖啡(中关村店)',
        postTimeMs: notifyTime.millisecondsSinceEpoch,
      );

      // 1. Ingest twice -> second is skipped by deterministic external_id.
      final first = await captureService.ingestNotifications([raw]);
      expect(first.insertedCount, 1);
      final second = await captureService.ingestNotifications([raw]);
      expect(second.insertedCount, 0);
      expect(second.skippedDuplicateCount, 1);

      // 2. User manually edits category & notes on the captured notification.
      final captured = await captureService.getRecentCapturedTransactions();
      expect(captured.length, 1);
      final notifyLocalId = captured.first.localId;
      final entertainmentCat = LocalCategory.builtinDefaults()
          .firstWhere((c) => c.id == 'cat_exp_entertainment');
      await importService.updateTransactionCategoryAndDetails(
        localId: notifyLocalId,
        newCategory: entertainmentCat,
        newNotes: '请客户喝咖啡',
        updateNotes: true,
        rememberMerchant: false,
      );

      // 3. Formal WeChat CSV arrives 40 seconds later with official 28-digit external_id.
      const csvText = '''
微信支付账单明细
----------------------微信支付账单明细列表--------------------
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-11-20 09:16:00,商户消费,瑞幸咖啡(中关村店),生椰拿铁,支出,¥18.90,零钱,支付成功,4200002498202611201234567890,M202611200001,/
''';
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(csvText)),
        fileName: 'wechat_align.csv',
      );
      expect(preview.newCount, 1);
      expect(preview.newRecordItems.first.alignedNotifyLocalId, notifyLocalId);
      expect(preview.newRecordItems.first.categoryId, 'cat_exp_entertainment');

      final commit = await importService.commitImportBatch(preview);
      expect(commit.insertedCount, 1);

      // 4. Verify single transaction in DB: upgraded to source='wechat' with official ID,
      //    and user's manual category + notes + mask are 100% preserved!
      final db = await dbHelper.database;
      final allRows = await db.query('transactions');
      expect(allRows.length, 1);
      final tx = OfflineTransaction.fromDatabaseMap(allRows.first);
      expect(tx.localId, notifyLocalId);
      expect(tx.source, 'wechat');
      expect(tx.externalId, '4200002498202611201234567890');
      expect(tx.productDesc, '生椰拿铁');
      expect(tx.categoryId, 'cat_exp_entertainment');
      expect(tx.notes, '请客户喝咖啡');
      expect(tx.isCategoryLocked, isTrue);
      expect(tx.isNotesLocked, isTrue);
    });

    test('skips incoming notification if official WeChat bill was already imported within ±10 minutes', () async {
      const csvText = '''
微信支付账单明细
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-11-20 12:00:00,商户消费,麦当劳,板烧鸡腿堡,支出,¥28.00,零钱,支付成功,4200002498202611209999888877,M202611200002,/
''';
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(csvText)),
        fileName: 'wechat_first.csv',
      );
      await importService.commitImportBatch(preview);

      final lateNotify = CapturedNotificationRaw(
        id: 'late1',
        packageName: 'com.tencent.mm',
        appLabel: '微信',
        title: '微信支付',
        text: '微信支付凭证：已支付¥28.00，收款方：麦当劳',
        postTimeMs: DateTime(2026, 11, 20, 12, 3, 0).millisecondsSinceEpoch,
      );
      final res = await captureService.ingestNotifications([lateNotify]);
      expect(res.insertedCount, 0);
      expect(res.skippedOfficialAlignedCount, 1);

      final db = await dbHelper.database;
      final allRows = await db.query('transactions');
      expect(allRows.length, 1);
    });

    testWidgets('AutoCaptureScreen renders and simulates parsing/ingesting a notification', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SureTheme.light,
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AutoCaptureScreen(
            autoCaptureService: captureService,
            importService: importService,
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }

      expect(find.text('Android 自动记账采集'), findsOneWidget);
      expect(find.text('通知栏实时自动记账'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('解析并入账'), findsOneWidget);

      await tester.tap(find.text('解析并入账'));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('最近自动捕获流水（1）'), findsOneWidget);
    });
  });
}
