import 'dart:convert';
import 'dart:typed_data';

import 'package:chinese_codec/chinese_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/cash_flow.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/services/cn_bank_bill_parser.dart';
import 'package:sure_mobile/services/cn_bank_import_service.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Module 3: CN Bank Statement Parser (UTF-8 / GB18030, Dual & Single Columns)', () {
    test('parses CMB dual-column GB18030 CSV with preamble, card tail, internal transfer & same-day same-amount preservation', () {
      const cmbCsv = '''
招商银行交易流水明细
卡号：6214830012341234
查询区间：2026-11-01 至 2026-11-30
交易日期,交易时间,支出,收入,余额,摘要,对方户名
2026-11-20,09:15:10,38.00,,18962.00,财付通-星巴克,财付通支付科技有限公司
2026-11-20,09:15:10,38.00,,18924.00,财付通-星巴克,财付通支付科技有限公司
2026-11-20,12:00:00,500.00,,18424.00,零钱充值,微信零钱
2026-11-20,18:00:00,,12500.00,30924.00,代发工资,某某科技有限公司
合计：共4笔
''';
      final gbBytes = Uint8List.fromList(gb18030.encode(cmbCsv));
      final res = CnBankBillParser.parseBankBillSync(
        bytes: gbBytes,
        fileName: 'cmb_202611.csv',
      );

      expect(res.bankCode, 'cmb');
      expect(res.bankName, '招商银行');
      expect(res.cardLast4, '1234');
      expect(res.accountId, 'local_bank_cmb_1234');
      expect(res.accountName, '招商银行(1234)');
      expect(res.parsed.fileEncoding, 'gb18030');
      expect(res.parsed.rows.length, 4);

      // Two identical-timestamp same-amount coffees get distinct external_ids via balance/seq!
      expect(res.parsed.rows[0].amountCents, 3800);
      expect(res.parsed.rows[1].amountCents, 3800);
      expect(res.parsed.rows[0].externalId, isNot(res.parsed.rows[1].externalId));

      // Self-transfer (`零钱充值`) marked internal & excluded.
      expect(res.parsed.rows[2].isInternalTransfer, isTrue);
      expect(res.parsed.rows[2].excluded, isTrue);

      // Salary income.
      expect(res.parsed.rows[3].nature, 'income');
      expect(res.parsed.rows[3].amountCents, 1250000);
    });

    test('parses single-column ICBC CSV with direction flag and credit card repayment exclusion', () {
      const icbcCsv = '''
中国工商银行明细对账单
账号：6222021001009988
交易日期,交易金额,借贷标志,交易摘要,对方户名,交易流水号
20261121,120.50,借,超市消费,盒马鲜生,ICBC2026112100000001
20261121,3000.00,借,信用卡还款,工商银行信用卡,ICBC2026112100000002
20261121,50.00,贷,消费退款,盒马鲜生,ICBC2026112100000003
''';
      final res = CnBankBillParser.parseBankBillSync(
        bytes: Uint8List.fromList(utf8.encode(icbcCsv)),
        fileName: 'icbc_bill.csv',
      );
      expect(res.bankCode, 'icbc');
      expect(res.cardLast4, '9988');
      expect(res.parsed.rows.length, 3);
      expect(res.parsed.rows[0].nature, 'expense');
      expect(res.parsed.rows[0].amountCents, 12050);
      expect(res.parsed.rows[0].externalId, 'ICBC2026112100000001');
      expect(res.parsed.rows[1].isInternalTransfer, isTrue);
      expect(res.parsed.rows[1].kind, 'cc_payment');
      expect(res.parsed.rows[2].isRefund, isTrue);
    });
  });

  group('Module 3: Bidirectional WeChat-Bank Cross-Channel Reconciliation', () {
    late DatabaseHelper dbHelper;
    late WechatImportService wechatService;
    late CnBankImportService bankService;
    late LocalCashFlowService cashFlowService;

    const wechatCardBoundCsv = '''
微信支付账单明细
交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注
2026-11-20 09:15:00,商户消费,星巴克(中关村店),美式咖啡,支出,¥38.00,招商银行储蓄卡(1234),支付成功,4200002498202611200000000001,M001,/
2026-11-20 14:00:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.90,零钱,支付成功,4200002498202611200000000002,M002,/
''';

    const cmbBankCsv = '''
招商银行交易流水明细
卡号：6214830012341234
交易日期,交易时间,支出,收入,余额,摘要,对方户名,流水号
2026-11-20,09:15:08,38.00,,18962.00,财付通-星巴克,财付通支付科技有限公司,CMB20261120001
2026-11-20,14:00:05,18.90,,18943.10,便利店刷卡消费,全家便利店,CMB20261120002
2026-11-20,16:00:00,500.00,,18443.10,零钱充值,微信零钱,CMB20261120003
''';

    setUp(() async {
      dbHelper = DatabaseHelper.isolated();
      await dbHelper.openAtPathForTest(inMemoryDatabasePath);
      wechatService = WechatImportService(dbHelper: dbHelper);
      bankService = CnBankImportService(dbHelper: dbHelper);
      cashFlowService = LocalCashFlowService(dbHelper: dbHelper);
    });

    tearDown(() async {
      await dbHelper.close();
    });

    test('WeChat first -> Bank second: reconciles card-bound Starbucks ¥38 once, keeps unrelated ¥18.90 bank purchase & excludes self-transfer', () async {
      // 1. Import WeChat bill first.
      final wPreview = await wechatService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(wechatCardBoundCsv)),
        fileName: 'wechat.csv',
      );
      await wechatService.commitImportBatch(wPreview);

      // 2. Import CMB bank statement second.
      final bPreview = await bankService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(cmbBankCsv)),
        fileName: 'cmb.csv',
      );
      expect(bPreview.reconciledDuplicateCount, 1);
      expect(bPreview.internalTransferCount, 1);
      // Preview net expense counts ONLY the non-reconciled ¥18.90 convenience store spend!
      expect(bPreview.netExpenseCents, 1890);

      await bankService.commitImportBatch(bPreview);

      // 3. Re-importing same bank CSV is 100% idempotent.
      final bPreview2 = await bankService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(cmbBankCsv)),
        fileName: 'cmb.csv',
      );
      expect(bPreview2.newCount, 0);
      expect(bPreview2.skippedDuplicateCount, 3);

      // 4. Total monthly spending across ALL accounts must be:
      //    WeChat Starbucks ¥38.00 + WeChat Luckin ¥18.90 + Bank FamilyMart ¥18.90 = ¥75.80 (7580 cents).
      //    NOT ¥113.80 (Starbucks counted once!) and NOT +¥500.00 (internal transfer excluded!).
      final summary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(summary.netExpenseCents, 3800 + 1890 + 1890);
      expect(summary.internalTransferCount, 1);

      // Verify bank Starbucks row carries reconciled_ref_id pointing to WeChat external_id.
      final db = await dbHelper.database;
      final bankStarbucks = await db.query(
        'transactions',
        where: "external_id = 'CMB20261120001'",
      );
      expect(bankStarbucks.length, 1);
      final tx = OfflineTransaction.fromDatabaseMap(bankStarbucks.first);
      expect(tx.isReconciledDuplicate, isTrue);
      expect(tx.excluded, isTrue);
      expect(tx.reconciledRefId, '4200002498202611200000000001');
    });

    test('Bank first -> WeChat second: reverse-reconciles existing bank row and restores it if WeChat batch is reverted', () async {
      // 1. Import CMB bank statement FIRST.
      final bPreview = await bankService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(cmbBankCsv)),
        fileName: 'cmb.csv',
      );
      expect(bPreview.reconciledDuplicateCount, 0);
      await bankService.commitImportBatch(bPreview);

      // Before WeChat arrives, bank spending is 38.00 + 18.90 = 56.90.
      var summary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(summary.netExpenseCents, 3800 + 1890);

      // 2. Import WeChat bill SECOND -> Step 2.6 reverse-reconciles CMB20261120001!
      final wPreview = await wechatService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(wechatCardBoundCsv)),
        fileName: 'wechat.csv',
      );
      final wCommit = await wechatService.commitImportBatch(wPreview);

      summary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(summary.netExpenseCents, 3800 + 1890 + 1890);

      // 3. Revert WeChat batch -> bank row CMB20261120001 is cleanly restored to active!
      await wechatService.revertImportBatch(wCommit.batchId);
      summary = await cashFlowService.getCashFlowSummary(
        range: CashFlowDateRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      );
      expect(summary.netExpenseCents, 3800 + 1890);

      final db = await dbHelper.database;
      final restored = await db.query(
        'transactions',
        where: "external_id = 'CMB20261120001'",
      );
      final tx = OfflineTransaction.fromDatabaseMap(restored.first);
      expect(tx.isReconciledDuplicate, isFalse);
      expect(tx.excluded, isFalse);
    });
  });
}
