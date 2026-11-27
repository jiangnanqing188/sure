import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/models/transaction.dart' as api;
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late Database db;
  late WechatImportService importService;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('sure_m1_dedup_');
    dbHelper = DatabaseHelper.isolated();
    db = await dbHelper.openAtPathForTest(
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

  group('T05: Idempotent dedup, 0x0F mask protection, no REPLACE, 37-col round-trip', () {
    test('skips duplicate external_id without overwriting manual edits across all 0x0F bits',
        () async {
      const csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-26 08:42:19,商户消费,瑞幸咖啡(科技园店),生椰拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465194101,/,/\r\n'
          '2026-11-26 10:15:00,商户消费,小众测试店,测试商品,支出,¥50.00,零钱,支付成功,4200002381920192837465194102,/,/\r\n';
      final bytes = Uint8List.fromList(utf8.encode(csv));

      final preview1 = await importService.buildPreview(
        bytes: bytes,
        fileName: 'batch1.csv',
      );
      expect(preview1.newCount, 2);
      final commit1 = await importService.commitImportBatch(preview1);
      expect(commit1.insertedCount, 2);

      final saved = await dbHelper.getTransactions(
        accountId: DatabaseHelper.defaultWechatAccountId,
      );
      final tx1 = OfflineTransaction.fromDatabaseMap(
        saved.firstWhere(
          (r) => r['external_id'] == '4200002381920192837465194101',
        ),
      );
      final tx2 = OfflineTransaction.fromDatabaseMap(
        saved.firstWhere(
          (r) => r['external_id'] == '4200002381920192837465194102',
        ),
      );

      // Edit tx1 category + notes => mask 0x01 | 0x04 = 5.
      final categories = await importService.getLocalCategories();
      final entertainmentCat =
          categories.firstWhere((c) => c.id == 'cat_exp_entertainment');
      final tx1Edited = await importService.updateTransactionCategoryAndDetails(
        localId: tx1.localId,
        newCategory: entertainmentCat,
        newNotes: '团建咖啡',
        updateNotes: true,
        rememberMerchant: false,
      );
      expect(tx1Edited.userModifiedMask, 5);
      expect(tx1Edited.syncStatus, SyncStatus.localOnly);

      // Edit tx2 accounting flags to internal transfer => mask includes 0x08.
      final transferCat = categories.firstWhere(
        (c) => c.id == LocalCategory.internalTransferCategoryId,
      );
      final tx2Edited = await importService.updateTransactionCategoryAndDetails(
        localId: tx2.localId,
        newCategory: transferCat,
        rememberMerchant: false,
      );
      expect(tx2Edited.userModifiedMask & OfflineTransaction.maskAccountingFlags,
          isNonZero);
      expect(tx2Edited.isInternalTransfer, isTrue);
      expect(tx2Edited.excluded, isTrue);

      // Verify full 37-column round-trip via toDatabaseMap/fromDatabaseMap.
      final roundTrip =
          OfflineTransaction.fromDatabaseMap(tx1Edited.toDatabaseMap());
      expect(roundTrip.occurredAt, tx1Edited.occurredAt);
      expect(roundTrip.amountCents, 1890);
      expect(roundTrip.source, 'wechat');
      expect(roundTrip.externalId, '4200002381920192837465194101');
      expect(roundTrip.userModifiedMask, 5);
      expect(roundTrip.notes, '团建咖啡');
      expect(roundTrip.syncStatus, SyncStatus.localOnly);

      // Verify mergeServerTransaction honors 0x01, 0x04, and 0x08 locks.
      final merged1 = tx1Edited.mergeServerTransaction(
        api.Transaction(
          id: 'srv_1',
          accountId: DatabaseHelper.defaultWechatAccountId,
          name: 'Server Name',
          date: '2026-11-26',
          amount: '18.90',
          currency: 'CNY',
          nature: 'expense',
          notes: 'Server Notes',
          categoryId: 'cat_exp_other',
          categoryName: 'Other',
          categoryProvided: true,
        ),
        accountId: DatabaseHelper.defaultWechatAccountId,
      );
      expect(merged1.categoryId, 'cat_exp_entertainment');
      expect(merged1.categoryName, '休闲娱乐');
      expect(merged1.notes, '团建咖啡');
      expect(merged1.externalId, '4200002381920192837465194101');
      expect(merged1.userModifiedMask, 5);

      final merged2 = tx2Edited.mergeServerTransaction(
        api.Transaction(
          id: 'srv_2',
          accountId: DatabaseHelper.defaultWechatAccountId,
          name: 'Server Name',
          date: '2026-11-26',
          amount: '50.00',
          currency: 'CNY',
          nature: 'expense',
          kind: 'standard',
          excluded: false,
        ),
        accountId: DatabaseHelper.defaultWechatAccountId,
      );
      expect(merged2.kind, 'funds_movement');
      expect(merged2.excluded, isTrue);
      expect(merged2.isInternalTransfer, isTrue);

      // Re-import the exact same file: preview skips both with protection notice.
      final preview2 = await importService.buildPreview(
        bytes: bytes,
        fileName: 'batch1.csv',
      );
      expect(preview2.hasActiveDuplicateFileWarning, isTrue);
      expect(preview2.commitCount, 0);
      expect(preview2.skippedDuplicateCount, 2);
      expect(
        preview2.skippedDuplicateItems.every((i) => i.isProtectedByUserMask),
        isTrue,
      );
      expect(
        preview2.skippedDuplicateItems
            .any((i) => i.reason.contains('休闲娱乐') && i.reason.contains('不覆盖')),
        isTrue,
      );

      // Direct DB conflict check: ConflictAlgorithm.ignore does not overwrite,
      // and DatabaseHelper.insertTransaction uses abort (never replace).
      final collidingRow = Map<String, dynamic>.from(tx1Edited.toDatabaseMap())
        ..['local_id'] = 'new_collision_id'
        ..['category_id'] = 'cat_exp_other'
        ..['category_name'] = '其他支出'
        ..['notes'] = 'OVERWRITTEN'
        ..['user_modified_mask'] = 0;

      final ignoredId = await db.insert(
        'transactions',
        collidingRow,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      expect(ignoredId, lessThanOrEqualTo(0));

      expect(
        () => dbHelper.insertTransaction(collidingRow),
        throwsException,
      );

      // Confirm original rows remain completely intact.
      final afterTx1 = await dbHelper.getTransactionByLocalId(tx1.localId);
      expect(afterTx1!['local_id'], tx1.localId);
      expect(afterTx1['category_name'], '休闲娱乐');
      expect(afterTx1['notes'], '团建咖啡');
      expect(afterTx1['user_modified_mask'], 5);

      final afterTx2 = await dbHelper.getTransactionByLocalId(tx2.localId);
      expect(afterTx2!['is_internal_transfer'], 1);
      expect(afterTx2['excluded'], 1);
      expect(
        (afterTx2['user_modified_mask'] as int) & 0x08,
        isNonZero,
      );
    });
  });

  group('T06: Same-day same-amount different external_id retention', () {
    test('retains both same-day same-amount transactions with distinct external_ids',
        () async {
      const csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-26 08:42:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465194102,/,/\r\n'
          '2026-11-26 14:15:00,商户消费,瑞幸咖啡,生椰拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465198831,/,/\r\n';
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'same_day.csv',
      );

      expect(preview.newCount, 2);
      expect(preview.skippedDuplicateCount, 0);

      final commit = await importService.commitImportBatch(preview);
      expect(commit.insertedCount, 2);

      final rows = await dbHelper.getTransactions(
        accountId: DatabaseHelper.defaultWechatAccountId,
      );
      expect(rows, hasLength(2));
      expect(
        rows.map((r) => r['external_id']).toSet(),
        {
          '4200002381920192837465194102',
          '4200002381920192837465198831',
        },
      );
    });
  });
}
