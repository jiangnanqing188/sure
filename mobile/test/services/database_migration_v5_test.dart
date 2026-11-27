import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/services/database_helper.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('T10: SQLite v4 -> v5 migration, absolute amount_cents backfill, and partial unique index', () {
    test('upgrades existing v4 db cleanly, backfills positive & negative amounts with .abs(), seeds 20 categories and default WeChat account',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('sure_m1_mig_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final dbPath = p.join(tempDir.path, 'sure_offline.db');

      // 1. Create an authentic v4 database and seed 2 legacy rows.
      final v4Db = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 4,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE transactions (
                local_id TEXT PRIMARY KEY,
                server_id TEXT,
                account_id TEXT NOT NULL,
                name TEXT NOT NULL,
                date TEXT NOT NULL,
                amount TEXT NOT NULL,
                currency TEXT NOT NULL,
                nature TEXT NOT NULL,
                notes TEXT,
                category_id TEXT,
                category_name TEXT,
                merchant_id TEXT,
                merchant_name TEXT,
                tag_ids TEXT DEFAULT '[]',
                tag_names TEXT DEFAULT '[]',
                amount_decimal TEXT,
                kind TEXT,
                excluded INTEGER,
                split_parent INTEGER,
                sync_status TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
            await db.execute('''
              CREATE TABLE accounts (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                balance TEXT NOT NULL,
                currency TEXT NOT NULL,
                classification TEXT,
                account_type TEXT NOT NULL,
                synced_at TEXT NOT NULL
              )
            ''');
          },
        ),
      );

      await v4Db.insert('transactions', {
        'local_id': 'legacy_exp_1',
        'server_id': 'srv_exp_1',
        'account_id': 'acct_srv_1',
        'name': 'Legacy Coffee',
        'date': '2026-10-01',
        'amount': '¥25.50',
        'currency': 'CNY',
        'nature': 'expense',
        'amount_decimal': null,
        'sync_status': 'synced',
        'created_at': '2026-10-01T10:00:00.000',
        'updated_at': '2026-10-01T10:00:00.000',
      });
      await v4Db.insert('transactions', {
        'local_id': 'legacy_inc_1',
        'server_id': 'srv_inc_1',
        'account_id': 'acct_srv_1',
        'name': 'Legacy Salary',
        'date': '2026-10-10',
        'amount': '¥12,500.00',
        'currency': 'CNY',
        'nature': 'income',
        'amount_decimal': '-12500.00',
        'sync_status': 'synced',
        'created_at': '2026-10-10T10:00:00.000',
        'updated_at': '2026-10-10T10:00:00.000',
      });
      await v4Db.close();

      // 2. Reopen via DatabaseHelper at v5.
      final helper = DatabaseHelper.isolated();
      addTearDown(helper.close);
      final v5Db = await helper.openAtPathForTest(
        dbPath,
        factory: databaseFactoryFfi,
      );

      // Verify pre-migration v4 backup file exists.
      expect(File('$dbPath.v4.bak').existsSync(), isTrue);

      // Verify all 39 columns exist on transactions (v5 37 cols + v6 2 reconcile cols).
      final tableInfo = await v5Db.rawQuery('PRAGMA table_info(transactions)');
      expect(tableInfo, hasLength(39));
      final colNames = tableInfo.map((c) => c['name']).toSet();
      expect(colNames, containsAll(['reconciled_ref_id', 'reconciled_reason']));

      // Verify legacy backfill: non-negative amount_cents (.abs() on -12500.00).
      final expRow = await helper.getTransactionByLocalId('legacy_exp_1');
      final incRow = await helper.getTransactionByLocalId('legacy_inc_1');
      expect(expRow!['amount_cents'], 2550);
      expect(expRow['source'], 'server');
      expect(incRow!['amount_cents'], 1250000);
      expect(incRow['source'], 'server');

      // Verify 20 default Chinese categories & default WeChat account.
      final categories = await v5Db.query('local_categories');
      expect(categories, hasLength(20));

      final wechatAccount =
          await helper.getAccountById(DatabaseHelper.defaultWechatAccountId);
      expect(wechatAccount, isNotNull);
      expect(wechatAccount!['name'], DatabaseHelper.defaultWechatAccountName);

      // Verify partial unique index blocks duplicate (account_id, source, external_id)
      // while allowing multiple rows with external_id = NULL.
      await v5Db.insert('transactions', {
        'local_id': 'm1',
        'account_id': 'local_wechat_wallet',
        'name': 'Manual 1',
        'date': '2026-11-01',
        'amount': '10.00',
        'currency': 'CNY',
        'nature': 'expense',
        'source': 'manual',
        'external_id': null,
        'sync_status': 'local_only',
        'created_at': '2026-11-01T10:00:00',
        'updated_at': '2026-11-01T10:00:00',
      });
      await v5Db.insert('transactions', {
        'local_id': 'm2',
        'account_id': 'local_wechat_wallet',
        'name': 'Manual 2',
        'date': '2026-11-01',
        'amount': '20.00',
        'currency': 'CNY',
        'nature': 'expense',
        'source': 'manual',
        'external_id': null,
        'sync_status': 'local_only',
        'created_at': '2026-11-01T10:01:00',
        'updated_at': '2026-11-01T10:01:00',
      });

      await v5Db.insert('transactions', {
        'local_id': 'w1',
        'account_id': 'local_wechat_wallet',
        'name': 'WeChat 1',
        'date': '2026-11-01',
        'amount': '15.00',
        'currency': 'CNY',
        'nature': 'expense',
        'source': 'wechat',
        'external_id': '4200001',
        'sync_status': 'local_only',
        'created_at': '2026-11-01T10:02:00',
        'updated_at': '2026-11-01T10:02:00',
      });
      final dupRowId = await v5Db.insert(
        'transactions',
        {
          'local_id': 'w2',
          'account_id': 'local_wechat_wallet',
          'name': 'WeChat 1 dup',
          'date': '2026-11-01',
          'amount': '15.00',
          'currency': 'CNY',
          'nature': 'expense',
          'source': 'wechat',
          'external_id': '4200001',
          'sync_status': 'local_only',
          'created_at': '2026-11-01T10:03:00',
          'updated_at': '2026-11-01T10:03:00',
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      expect(dupRowId, lessThanOrEqualTo(0));
    });
  });
}
