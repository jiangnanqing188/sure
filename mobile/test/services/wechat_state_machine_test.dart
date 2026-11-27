import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/cash_flow.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late WechatImportService importService;
  late LocalCashFlowService cashFlowService;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('sure_m1_state_');
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(
      p.join(tempDir.path, 'test.db'),
      factory: databaseFactoryFfi,
    );
    importService = WechatImportService(dbHelper: dbHelper);
    cashFlowService = LocalCashFlowService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('T07: WeChat state machine & cross-period excess refund protection', () {
    test('handles product_desc refunds, insurance exclusion, expired red packets, in-transit interception, and non-negative net expense',
        () async {
      const csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          // 1. product_desc refund with income + 商户消费 + 已存入零钱
          '2026-11-10 10:00:00,商户消费,某商城,订单退款-xxx,收入,¥30.00,零钱,已存入零钱,4200002381920192837465191001,/,/\r\n'
          // 2. Insurance product containing '退款' must NOT be treated as refund
          '2026-11-11 11:00:00,商户消费,某保险公司,运费险退款保障服务,支出,¥2.00,零钱,支付成功,4200002381920192837465191002,/,/\r\n'
          // 3. Expired red packet: expense + return pair
          '2026-11-12 12:00:00,微信红包,张三,恭喜发财,支出,¥50.00,零钱,已过期,1000050001920192837465191003,/,/\r\n'
          '2026-11-13 12:00:05,微信红包,张三,红包退回-已过期,收入,¥50.00,零钱,已退还,1000050001920192837465191004,/,/\r\n'
          // 4. In-transit: must be intercepted and NOT inserted into DB
          '2026-11-14 13:00:00,转账,李四,待收款,支出,¥80.00,零钱,等待对方收钱,1000050001920192837465191005,/,/\r\n'
          // 5. Additional spending & cross-month refund & real income
          '2026-11-15 14:00:00,商户消费,瑞幸咖啡,咖啡,支出,¥148.00,零钱,支付成功,4200002381920192837465191006,/,/\r\n'
          '2026-11-16 15:00:00,商户消费退款,京东商城,订单退款-10月订单,收入,¥470.00,零钱,已退回,5000001234920192837465191007,/,/\r\n'
          '2026-11-17 16:00:00,转账,某公司,11月工资,收入,¥1000.00,零钱,已存入零钱,1000050001920192837465191008,/,/\r\n';

      // Verify here: gross expense = 200 (2 + 50 + 148), refunds = 500 (30 + 50 + 470 = 550 -> adjust 470 to 420 so refunds = 500)
      final adjustedCsv = csv.replaceAll('¥470.00', '¥420.00');
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(adjustedCsv)),
        fileName: 'state_machine.csv',
      );

      expect(preview.skippedInTransitCount, 1);
      expect(preview.newRefundItems, hasLength(3));
      expect(preview.newRecordItems, hasLength(4));

      // Verify insurance row is expense, not refund.
      final insuranceItem = preview.newRecordItems
          .firstWhere((i) => i.externalId == '4200002381920192837465191002');
      expect(insuranceItem.isRefund, isFalse);
      expect(insuranceItem.nature, 'expense');

      // Verify product_desc refund row is refund.
      final descRefundItem = preview.newRefundItems
          .firstWhere((i) => i.externalId == '4200002381920192837465191001');
      expect(descRefundItem.isRefund, isTrue);

      // Preview totals check.
      expect(preview.grossExpenseCents, 20000);
      expect(preview.refundOffsetCents, 50000);
      expect(preview.netExpenseCents, 0);
      expect(preview.excessRefundCents, 30000);
      expect(preview.totalIncomeCents, 100000);
      expect(preview.netSavingsCents, 130000);

      await importService.commitImportBatch(preview);

      // In-transit row must NOT exist in DB.
      final allRows = await dbHelper.getTransactions();
      expect(
        allRows.any((r) => r['external_id'] == '1000050001920192837465191005'),
        isFalse,
      );

      final summary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
        ),
      );
      expect(summary.grossExpenseCents, 20000);
      expect(summary.refundOffsetCents, 50000);
      expect(summary.netExpenseCents, 0);
      expect(summary.excessRefundCents, 30000);
      expect(summary.realIncomeCents, 100000);
      expect(summary.netSavingsCents, 130000);
      for (final c in summary.report.expenseCategories) {
        expect(c.percentage.isNaN, isFalse);
        expect(c.percentage.isInfinite, isFalse);
        expect(c.percentage, greaterThan(0));
      }
    });

    test('matches EXPECTED.md full 16-row fixture and November excess-refund slice exactly',
        () async {
      final bytes = await File('../../docs/module1/fixtures/wechat_utf8_bom.csv')
          .readAsBytes();
      final preview = await importService.buildPreview(
        bytes: bytes,
        fileName: 'wechat_utf8_bom.csv',
      );

      expect(preview.totalRows, 16);
      expect(preview.commitCount, 12);
      expect(preview.refundCount, 3);
      expect(preview.internalTransferCount, 1);
      expect(preview.skippedZeroCount, 1);
      expect(preview.errorCount, 2);
      expect(preview.skippedInTransitCount, 1);
      expect(preview.skippedOrIgnoredCount, 2); // 0 dup + 1 zero + 1 in-transit

      expect(preview.grossExpenseCents, 701540);
      expect(preview.refundOffsetCents, 698750);
      expect(preview.netExpenseCents, 2790);
      expect(preview.excessRefundCents, 0);
      expect(preview.totalIncomeCents, 1250000);
      expect(preview.netSavingsCents, 1247210);

      await importService.commitImportBatch(preview);

      // Full Oct-Nov cash flow matches EXPECTED.md.
      final fullRangeSummary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 10, 1),
          DateTime(2026, 11, 30),
        ),
      );
      expect(fullRangeSummary.grossExpenseCents, 701540);
      expect(fullRangeSummary.refundOffsetCents, 698750);
      expect(fullRangeSummary.netExpenseCents, 2790);
      expect(fullRangeSummary.excessRefundCents, 0);
      expect(fullRangeSummary.realIncomeCents, 1250000);
      expect(fullRangeSummary.netSavingsCents, 1247210);
      expect(fullRangeSummary.internalTransferCount, 1);

      // November slice: row 14 (689900 refund) + row 16 (200 insurance expense).
      final novSummary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
        ),
      );
      expect(novSummary.grossExpenseCents, 200);
      expect(novSummary.refundOffsetCents, 689900);
      expect(novSummary.netExpenseCents, 0);
      expect(novSummary.excessRefundCents, 689700);
    });
  });
}
