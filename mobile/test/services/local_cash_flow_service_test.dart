import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/cash_flow.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late LocalCashFlowService service;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('sure_m1_cf_');
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(
      p.join(tempDir.path, 'test.db'),
      factory: databaseFactoryFfi,
    );
    service = LocalCashFlowService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('T11: LocalCashFlowService positive-only category ranking & zero-division guard', () {
    test('excludes negative net category and computes percentages over positive sum only',
        () async {
      final db = await dbHelper.database;

      // Category A (shopping): ¥100 spend - ¥150 cross-month refund = -¥50 net.
      await db.insert('transactions', {
        'local_id': 'cf_1',
        'account_id': DatabaseHelper.defaultWechatAccountId,
        'name': 'Shop A',
        'date': '2026-11-05',
        'amount': '100.00',
        'amount_cents': 10000,
        'currency': 'CNY',
        'nature': 'expense',
        'category_id': 'cat_exp_shopping',
        'category_name': '日常购物',
        'excluded': 0,
        'is_refund': 0,
        'is_internal_transfer': 0,
        'sync_status': 'local_only',
        'created_at': '2026-11-05T10:00:00',
        'updated_at': '2026-11-05T10:00:00',
      });
      await db.insert('transactions', {
        'local_id': 'cf_2',
        'account_id': DatabaseHelper.defaultWechatAccountId,
        'name': 'Refund A',
        'date': '2026-11-06',
        'amount': '150.00',
        'amount_cents': 15000,
        'currency': 'CNY',
        'nature': 'income',
        'category_id': 'cat_exp_shopping',
        'category_name': '日常购物',
        'excluded': 0,
        'is_refund': 1,
        'is_internal_transfer': 0,
        'sync_status': 'local_only',
        'created_at': '2026-11-06T10:00:00',
        'updated_at': '2026-11-06T10:00:00',
      });
      // Category B (dining): ¥200 net
      await db.insert('transactions', {
        'local_id': 'cf_3',
        'account_id': DatabaseHelper.defaultWechatAccountId,
        'name': 'Dining B',
        'date': '2026-11-07',
        'amount': '200.00',
        'amount_cents': 20000,
        'currency': 'CNY',
        'nature': 'expense',
        'category_id': 'cat_exp_dining',
        'category_name': '餐饮美食',
        'excluded': 0,
        'is_refund': 0,
        'is_internal_transfer': 0,
        'sync_status': 'local_only',
        'created_at': '2026-11-07T10:00:00',
        'updated_at': '2026-11-07T10:00:00',
      });
      // Category C (transport): ¥300 net
      await db.insert('transactions', {
        'local_id': 'cf_4',
        'account_id': DatabaseHelper.defaultWechatAccountId,
        'name': 'Transport C',
        'date': '2026-11-08',
        'amount': '300.00',
        'amount_cents': 30000,
        'currency': 'CNY',
        'nature': 'expense',
        'category_id': 'cat_exp_transport',
        'category_name': '交通出行',
        'excluded': 0,
        'is_refund': 0,
        'is_internal_transfer': 0,
        'sync_status': 'local_only',
        'created_at': '2026-11-08T10:00:00',
        'updated_at': '2026-11-08T10:00:00',
      });

      final summary = await service.getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
        ),
      );

      expect(summary.grossExpenseCents, 60000);
      expect(summary.refundOffsetCents, 15000);
      expect(summary.netExpenseCents, 45000);
      expect(summary.excessRefundCents, 0);

      // Only B (¥200) and C (¥300) appear in ranking; denominator is 500 -> 40% & 60%.
      final cats = summary.report.expenseCategories;
      expect(cats, hasLength(2));
      expect(cats[0].categoryId, 'cat_exp_transport');
      expect(cats[0].percentage, closeTo(60.0, 0.001));
      expect(cats[1].categoryId, 'cat_exp_dining');
      expect(cats[1].percentage, closeTo(40.0, 0.001));
    });

    test('returns empty expense categories without NaN/Infinity when month only has refunds',
        () async {
      final db = await dbHelper.database;
      await db.insert('transactions', {
        'local_id': 'cf_only_ref',
        'account_id': DatabaseHelper.defaultWechatAccountId,
        'name': 'Cross-month refund',
        'date': '2026-12-01',
        'amount': '500.00',
        'amount_cents': 50000,
        'currency': 'CNY',
        'nature': 'income',
        'category_id': 'cat_spec_refund',
        'category_name': '退款冲抵',
        'excluded': 0,
        'is_refund': 1,
        'is_internal_transfer': 0,
        'sync_status': 'local_only',
        'created_at': '2026-12-01T10:00:00',
        'updated_at': '2026-12-01T10:00:00',
      });

      final summary = await service.getCashFlowSummary(
        range: CashFlowDateRange(
          DateTime(2026, 12, 1),
          DateTime(2026, 12, 31),
        ),
      );

      expect(summary.netExpenseCents, 0);
      expect(summary.excessRefundCents, 50000);
      expect(summary.netSavingsCents, 50000);
      expect(summary.report.expenseCategories, isEmpty);
      expect(summary.report.isEmpty, isTrue);
    });
  });
}
