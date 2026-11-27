import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late WechatImportService importService;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('sure_m1_batch_');
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(
      p.join(tempDir.path, 'test.db'),
      factory: databaseFactoryFfi,
    );
    importService = WechatImportService(dbHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  group('T08: Batch revert, orphan cleanup, Step 2.5 reverse relink, and mask protection', () {
    test('reverts B1 cleaning orphan refund_ref_id, preserves locked refund category, and Step 2.5 relinks on reimport',
        () async {
      const b1Csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-10-08 20:00:00,商户消费,永辉超市,日用品,支出,¥120.00,零钱,已全额退款,4200002381920192837465190001,ORD_EXP_1,/\r\n'
          '2026-10-09 09:00:00,商户消费,瑞幸咖啡,拿铁,支出,¥25.00,零钱,已全额退款,4200002381920192837465190002,ORD_EXP_2,/\r\n';
      final b1Bytes = Uint8List.fromList(utf8.encode(b1Csv));

      const b2Csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-02 10:00:00,商户消费退款,永辉超市,订单退款-ORD_EXP_1,收入,¥120.00,零钱,已退回,5000001234920192837465190001,/,/\r\n'
          '2026-11-03 10:00:00,商户消费退款,瑞幸咖啡,订单退款-ORD_EXP_2,收入,¥25.00,零钱,已退回,5000001234920192837465190002,/,/\r\n';
      final b2Bytes = Uint8List.fromList(utf8.encode(b2Csv));

      // 1. Commit B1 (EXP_1 -> 日常购物, EXP_2 -> 餐饮美食)
      final p1 = await importService.buildPreview(
        bytes: b1Bytes,
        fileName: 'oct.csv',
      );
      final c1 = await importService.commitImportBatch(p1);
      expect(c1.insertedCount, 2);

      // Edit EXP_2 inside B1 manually so countModifiedInBatch(B1) == 1.
      final allAfterB1 = await dbHelper.getTransactions();
      final exp2Row = allAfterB1.firstWhere(
        (r) => r['external_id'] == '4200002381920192837465190002',
      );
      final categories = await importService.getLocalCategories();
      final entertainmentCat =
          categories.firstWhere((c) => c.id == 'cat_exp_entertainment');
      await importService.updateTransactionCategoryAndDetails(
        localId: exp2Row['local_id'] as String,
        newCategory: entertainmentCat,
        rememberMerchant: false,
      );
      expect(await importService.countModifiedInBatch(c1.batchId), 1);

      // 2. Commit B2: REF_1 links EXP_1 (日常购物), REF_2 links EXP_2 (餐饮/休闲娱乐)
      final p2 = await importService.buildPreview(
        bytes: b2Bytes,
        fileName: 'nov_refunds.csv',
      );
      expect(p2.newRefundItems, hasLength(2));
      final c2 = await importService.commitImportBatch(p2);
      expect(c2.insertedCount, 2);

      // Verify initial links and manually lock REF_2 category to 其他收入.
      final afterB2 = await dbHelper.getTransactions();
      final ref1Before = afterB2.firstWhere(
        (r) => r['external_id'] == '5000001234920192837465190001',
      );
      final ref2Before = afterB2.firstWhere(
        (r) => r['external_id'] == '5000001234920192837465190002',
      );
      expect(ref1Before['refund_ref_id'], '4200002381920192837465190001');
      expect(ref1Before['category_id'], 'cat_exp_shopping');
      expect(ref2Before['refund_ref_id'], '4200002381920192837465190002');

      final otherIncomeCat = categories
          .firstWhere((c) => c.id == LocalCategory.otherIncomeCategoryId);
      // Note: editing REF_2 category via normal DB update with mask & 1 != 0
      // (keeping is_refund = 1 so it stays a refund with user-locked category).
      final db = await dbHelper.database;
      await db.update(
        'transactions',
        {
          'category_id': otherIncomeCat.id,
          'category_name': otherIncomeCat.name,
          'classify_source': 'manual',
          'user_modified_mask': 1,
        },
        where: 'local_id = ?',
        whereArgs: [ref2Before['local_id']],
      );

      // 3. Revert B1.
      final revertResult = await importService.revertImportBatch(c1.batchId);
      expect(revertResult.alreadyReverted, isFalse);
      expect(revertResult.deletedCount, 2);

      // Verify idempotent second revert returns alreadyReverted=true, deleted=0.
      final secondRevert = await importService.revertImportBatch(c1.batchId);
      expect(secondRevert.alreadyReverted, isTrue);
      expect(secondRevert.deletedCount, 0);

      // Verify REF_1 has refund_ref_id = NULL & reset to cat_spec_refund,
      // while REF_2 has refund_ref_id = NULL & KEEPS user-locked 其他收入.
      final ref1Reverted =
          await dbHelper.getTransactionByLocalId(ref1Before['local_id'] as String);
      final ref2Reverted =
          await dbHelper.getTransactionByLocalId(ref2Before['local_id'] as String);
      expect(ref1Reverted!['refund_ref_id'], isNull);
      expect(ref1Reverted['category_id'], LocalCategory.refundOffsetCategoryId);
      expect(ref1Reverted['category_name'], LocalCategory.refundOffsetCategoryName);

      expect(ref2Reverted!['refund_ref_id'], isNull);
      expect(ref2Reverted['category_id'], LocalCategory.otherIncomeCategoryId);
      expect(ref2Reverted['category_name'], LocalCategory.otherIncomeCategoryName);

      // 4. Re-import B1' (same file SHA-256 must NOT show active duplicate warning).
      final p1Reimport = await importService.buildPreview(
        bytes: b1Bytes,
        fileName: 'oct.csv',
      );
      expect(p1Reimport.hasActiveDuplicateFileWarning, isFalse);
      expect(p1Reimport.newCount, 2);

      final c1Reimport = await importService.commitImportBatch(p1Reimport);
      expect(c1Reimport.insertedCount, 2);

      // Step 2.5 reverse-relinked REF_1 -> EXP_1 (restoring 日常购物) and
      // REF_2 -> EXP_2 (keeping user-locked 其他收入).
      final ref1Final =
          await dbHelper.getTransactionByLocalId(ref1Before['local_id'] as String);
      final ref2Final =
          await dbHelper.getTransactionByLocalId(ref2Before['local_id'] as String);
      expect(ref1Final!['refund_ref_id'], '4200002381920192837465190001');
      expect(ref1Final['category_id'], 'cat_exp_shopping');
      expect(ref1Final['category_name'], '日常购物');

      expect(ref2Final!['refund_ref_id'], '4200002381920192837465190002');
      expect(ref2Final['category_id'], LocalCategory.otherIncomeCategoryId);
      expect(ref2Final['category_name'], LocalCategory.otherIncomeCategoryName);
    });
  });
}
