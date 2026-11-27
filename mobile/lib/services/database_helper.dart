import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/local_category.dart';
import '../utils/wechat_amount_utils.dart';
import 'log_service.dart';
import 'telemetry_service.dart';

class DatabaseHelper {
  static const int currentDatabaseVersion = 6;
  static const String defaultWechatAccountId = 'local_wechat_wallet';
  static const String defaultWechatAccountName = '微信零钱';

  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  static final Map<String, Map<String, dynamic>> _memoryTransactions = {};
  static final Map<String, Map<String, dynamic>> _memoryAccounts = {};
  static bool _webStorageLogged = false;

  final LogService _log = LogService.instance;
  Database? _overrideDatabase;
  final bool _isIsolated;

  DatabaseHelper._init() : _isIsolated = false;

  /// Creates an isolated helper instance for unit/integration tests so parallel
  /// test suites never share singleton database handles.
  @visibleForTesting
  DatabaseHelper.isolated() : _isIsolated = true;

  @visibleForTesting
  DatabaseHelper.forTest(Database db)
      : _overrideDatabase = db,
        _isIsolated = true;

  bool get _useInMemoryStore => kIsWeb && !_isIsolated;

  void _ensureWebStoreReady() {
    if (!_useInMemoryStore || _webStorageLogged) return;
    _webStorageLogged = true;
    _log.info(
      'DatabaseHelper',
      'Using in-memory storage on web (sqflite is not supported in browser builds).',
    );
  }

  int _compareDesc(String? left, String? right) {
    return (right ?? '').compareTo(left ?? '');
  }

  int _compareAsc(String? left, String? right) {
    return (left ?? '').compareTo(right ?? '');
  }

  Future<Database> get database async {
    if (_overrideDatabase != null) return _overrideDatabase!;
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      throw StateError('sqflite database is not available on web.');
    }
    if (_database != null) return _database!;

    try {
      _database = await _initDB('sure_offline.db');
      return _database!;
    } catch (e, stackTrace) {
      _log.error('DatabaseHelper',
          'Error initializing local database sure_offline.db: ${e.runtimeType}');
      unawaited(TelemetryService.instance.captureHandledException(
        e,
        stackTrace,
        operation: 'database.open',
      ));
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stackTrace,
          library: 'database_helper',
          context: ErrorDescription('while opening sure_offline.db'),
        ),
      );
      rethrow;
    }
  }

  /// Opens (or upgrades) a database at [path] using this helper's production
  /// v5 schema creation/migration hooks. Intended for `sqflite_common_ffi` tests.
  @visibleForTesting
  Future<Database> openAtPathForTest(
    String path, {
    DatabaseFactory? factory,
  }) async {
    await _backupLegacyDbIfNeeded(path);
    final dbFactory = factory ?? databaseFactory;
    final db = await dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: currentDatabaseVersion,
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
      ),
    );
    _overrideDatabase = db;
    return db;
  }

  @visibleForTesting
  void setDatabaseForTest(Database? db) {
    _overrideDatabase = db;
  }

  Future<Database> _initDB(String filePath) async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, filePath);
      await _backupLegacyDbIfNeeded(path);

      return await openDatabase(
        path,
        version: currentDatabaseVersion,
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
      );
    } catch (e, stackTrace) {
      _log.error(
        'DatabaseHelper',
        'Error opening database file "$filePath": ${e.runtimeType}',
      );
      unawaited(TelemetryService.instance.captureHandledException(
        e,
        stackTrace,
        operation: 'database.initialize',
      ));
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stackTrace,
          library: 'database_helper',
          context: ErrorDescription('while initializing the sqflite database'),
        ),
      );
      rethrow;
    }
  }

  /// Reads SQLite header `user_version` (bytes 60..63 big-endian) and saves a
  /// one-time pre-migration snapshot before upgrading a v1..v4 database to v5.
  Future<void> _backupLegacyDbIfNeeded(String path) async {
    if (kIsWeb || path == inMemoryDatabasePath) return;
    try {
      final file = File(path);
      if (!await file.exists()) return;
      final length = await file.length();
      if (length < 100) return;
      final raf = await file.open();
      final header = await raf.read(64);
      await raf.close();
      if (header.length < 64) return;
      final userVersion = (header[60] << 24) |
          (header[61] << 16) |
          (header[62] << 8) |
          header[63];
      if (userVersion > 0 && userVersion < currentDatabaseVersion) {
        final backupPath = '$path.v$userVersion.bak';
        if (!await File(backupPath).exists()) {
          await file.copy(backupPath);
        }
      }
    } catch (_) {
      // Best-effort safety snapshot must never block database opening.
    }
  }

  Future<void> _createDB(Database db, int version) async {
    try {
      // Transactions table (37 columns: v4 22 cols + v5 15 cols)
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
          updated_at TEXT NOT NULL,
          occurred_at TEXT,
          amount_cents INTEGER,
          source TEXT,
          external_id TEXT,
          merchant_order_id TEXT,
          payment_method TEXT,
          raw_type TEXT,
          raw_status TEXT,
          product_desc TEXT,
          import_batch_id TEXT,
          user_modified_mask INTEGER NOT NULL DEFAULT 0,
          classify_source TEXT,
          is_refund INTEGER NOT NULL DEFAULT 0,
          refund_ref_id TEXT,
          is_internal_transfer INTEGER NOT NULL DEFAULT 0,
          reconciled_ref_id TEXT,
          reconciled_reason TEXT
        )
      ''');

      // Accounts table (cached from server + default local WeChat account)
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

      await _createV5AuxiliaryTablesAndIndexes(db);
      await _createV6Indexes(db);
      await _seedV5Defaults(db);
    } catch (e, stackTrace) {
      _log.error(
        'DatabaseHelper',
        'Error creating local database schema: ${e.runtimeType}',
      );
      unawaited(TelemetryService.instance.captureHandledException(
        e,
        stackTrace,
        operation: 'database.create_schema',
      ));
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stackTrace,
          library: 'database_helper',
          context: ErrorDescription('while creating tables and indexes'),
        ),
      );
      rethrow;
    }
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      if (!columnNames.contains('category_id')) {
        await db
            .execute('ALTER TABLE transactions ADD COLUMN category_id TEXT');
      }
      if (!columnNames.contains('category_name')) {
        await db
            .execute('ALTER TABLE transactions ADD COLUMN category_name TEXT');
      }
    }
    if (oldVersion < 3) {
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      if (!columnNames.contains('merchant_id')) {
        await db
            .execute('ALTER TABLE transactions ADD COLUMN merchant_id TEXT');
      }
      if (!columnNames.contains('merchant_name')) {
        await db
            .execute('ALTER TABLE transactions ADD COLUMN merchant_name TEXT');
      }
      if (!columnNames.contains('tag_ids')) {
        await db.execute(
            "ALTER TABLE transactions ADD COLUMN tag_ids TEXT DEFAULT '[]'");
      }
      if (!columnNames.contains('tag_names')) {
        await db.execute(
            "ALTER TABLE transactions ADD COLUMN tag_names TEXT DEFAULT '[]'");
      }
    }
    if (oldVersion < 4) {
      // Exact amount, kind and split/excluded flags from the transactions
      // index. Rows cached before this stay null until the next sync.
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      const added = {
        'amount_decimal': 'TEXT',
        'kind': 'TEXT',
        'excluded': 'INTEGER',
        'split_parent': 'INTEGER',
      };
      for (final column in added.entries) {
        if (!columnNames.contains(column.key)) {
          await db.execute(
              'ALTER TABLE transactions ADD COLUMN ${column.key} ${column.value}');
        }
      }
    }
    if (oldVersion < 5) {
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      const addedV5 = <String, String>{
        'occurred_at': 'TEXT',
        'amount_cents': 'INTEGER',
        'source': 'TEXT',
        'external_id': 'TEXT',
        'merchant_order_id': 'TEXT',
        'payment_method': 'TEXT',
        'raw_type': 'TEXT',
        'raw_status': 'TEXT',
        'product_desc': 'TEXT',
        'import_batch_id': 'TEXT',
        'user_modified_mask': 'INTEGER NOT NULL DEFAULT 0',
        'classify_source': 'TEXT',
        'is_refund': 'INTEGER NOT NULL DEFAULT 0',
        'refund_ref_id': 'TEXT',
        'is_internal_transfer': 'INTEGER NOT NULL DEFAULT 0',
      };
      for (final column in addedV5.entries) {
        if (!columnNames.contains(column.key)) {
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN ${column.key} ${column.value}',
          );
        }
      }

      // Safe v4 row backfill: preserve source='server' and parse amount_cents >= 0.
      await db.execute('''
        UPDATE transactions
        SET source = 'server'
        WHERE source IS NULL AND server_id IS NOT NULL
      ''');

      final rowsToBackfill = await db.query(
        'transactions',
        columns: [
          'local_id',
          'amount_decimal',
          'amount',
          'category_id',
          'classify_source',
        ],
        where: 'amount_cents IS NULL OR classify_source IS NULL',
      );
      for (final row in rowsToBackfill) {
        final localId = row['local_id'] as String;
        final updates = <String, Object?>{};
        final parsedCents = WechatAmountUtils.parseLegacyBackfillCents(
              row['amount_decimal'] as String?,
            ) ??
            WechatAmountUtils.parseLegacyBackfillCents(
              row['amount'] as String?,
            );
        if (parsedCents != null) {
          updates['amount_cents'] = parsedCents;
        }
        if (row['classify_source'] == null) {
          final catId = row['category_id'] as String?;
          updates['classify_source'] =
              (catId != null && catId.isNotEmpty) ? 'server' : 'unclassified';
        }
        if (updates.isNotEmpty) {
          await db.update(
            'transactions',
            updates,
            where: 'local_id = ?',
            whereArgs: [localId],
          );
        }
      }

      await _createV5AuxiliaryTablesAndIndexes(db);
      await _seedV5Defaults(db);
    }
    if (oldVersion < 6) {
      final columns = await db.rawQuery('PRAGMA table_info(transactions)');
      final columnNames = columns.map((c) => c['name'] as String).toSet();
      const addedV6 = <String, String>{
        'reconciled_ref_id': 'TEXT',
        'reconciled_reason': 'TEXT',
      };
      for (final column in addedV6.entries) {
        if (!columnNames.contains(column.key)) {
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN ${column.key} ${column.value}',
          );
        }
      }
      await _createV6Indexes(db);
    }
  }

  Future<void> _createV6Indexes(Database db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_reconciled_ref_id
      ON transactions(reconciled_ref_id)
      WHERE reconciled_ref_id IS NOT NULL
    ''');
  }

  Future<void> _createV5AuxiliaryTablesAndIndexes(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_categories (
        id TEXT PRIMARY KEY,
        parent_id TEXT,
        name TEXT NOT NULL,
        direction TEXT NOT NULL CHECK (direction IN ('expense', 'income', 'special')),
        color TEXT NOT NULL,
        lucide_icon TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        is_builtin INTEGER NOT NULL DEFAULT 1,
        is_archived INTEGER NOT NULL DEFAULT 0,
        server_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS merchant_rules (
        id TEXT PRIMARY KEY,
        normalized_merchant TEXT NOT NULL,
        raw_merchant_sample TEXT,
        direction TEXT NOT NULL DEFAULT 'expense'
          CHECK (direction IN ('expense', 'income', 'any')),
        category_id TEXT NOT NULL,
        match_type TEXT NOT NULL DEFAULT 'exact'
          CHECK (match_type IN ('exact', 'prefix', 'contains')),
        priority INTEGER NOT NULL DEFAULT 100,
        hit_count INTEGER NOT NULL DEFAULT 0,
        last_hit_at TEXT,
        source TEXT NOT NULL DEFAULT 'user'
          CHECK (source IN ('user', 'seed', 'imported')),
        is_enabled INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES local_categories(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS import_batches (
        id TEXT PRIMARY KEY,
        source TEXT NOT NULL,
        account_id TEXT NOT NULL,
        file_name TEXT NOT NULL,
        file_type TEXT NOT NULL CHECK (file_type IN ('csv', 'xlsx')),
        file_encoding TEXT,
        file_sha256 TEXT,
        period_start TEXT,
        period_end TEXT,
        currency TEXT NOT NULL DEFAULT 'CNY',
        total_rows INTEGER NOT NULL DEFAULT 0,
        inserted_count INTEGER NOT NULL DEFAULT 0,
        skipped_duplicate_count INTEGER NOT NULL DEFAULT 0,
        skipped_zero_count INTEGER NOT NULL DEFAULT 0,
        refund_count INTEGER NOT NULL DEFAULT 0,
        transfer_count INTEGER NOT NULL DEFAULT 0,
        error_count INTEGER NOT NULL DEFAULT 0,
        gross_expense_cents INTEGER NOT NULL DEFAULT 0,
        refund_offset_cents INTEGER NOT NULL DEFAULT 0,
        net_expense_cents INTEGER NOT NULL DEFAULT 0,
        excess_refund_cents INTEGER NOT NULL DEFAULT 0,
        total_income_cents INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'active'
          CHECK (status IN ('active', 'reverted', 'failed')),
        reverted_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Existing transaction indexes (idempotent)
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_sync_status
      ON transactions(sync_status)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_account_id
      ON transactions(account_id)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_date
      ON transactions(date DESC)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_server_id
      ON transactions(server_id)
    ''');

    // v5 transaction indexes (including partial unique dedup index)
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_transactions_account_source_external_id
      ON transactions(account_id, source, external_id)
      WHERE external_id IS NOT NULL
        AND external_id != ''
        AND source IS NOT NULL
        AND source != ''
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_import_batch_id
      ON transactions(import_batch_id)
      WHERE import_batch_id IS NOT NULL
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_date_occurred
      ON transactions(date DESC, occurred_at DESC, created_at DESC)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_category_date
      ON transactions(category_id, date DESC)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_transactions_refund_ref_id
      ON transactions(refund_ref_id)
      WHERE refund_ref_id IS NOT NULL
    ''');

    // local_categories indexes
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_local_categories_name_active
      ON local_categories(name)
      WHERE is_archived = 0
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_categories_direction_sort
      ON local_categories(direction, sort_order ASC)
      WHERE is_archived = 0
    ''');

    // merchant_rules indexes
    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS idx_merchant_rules_unique_exact
      ON merchant_rules(normalized_merchant, direction)
      WHERE match_type = 'exact' AND is_enabled = 1
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_merchant_rules_category_id
      ON merchant_rules(category_id)
    ''');

    // import_batches indexes
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_import_batches_created_at
      ON import_batches(created_at DESC)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_import_batches_account_status
      ON import_batches(account_id, status)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_import_batches_sha256_active
      ON import_batches(account_id, file_sha256)
      WHERE status = 'active' AND file_sha256 IS NOT NULL
    ''');
  }

  Future<void> _seedV5Defaults(DatabaseExecutor db) async {
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    for (final category in LocalCategory.builtinDefaults(now: now)) {
      await db.insert(
        'local_categories',
        category.toDatabaseMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }

    await db.insert(
      'accounts',
      {
        'id': defaultWechatAccountId,
        'name': defaultWechatAccountName,
        'balance': '0.00',
        'currency': 'CNY',
        'classification': 'asset',
        'account_type': 'depository',
        'synced_at': nowIso,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Ensures the default local WeChat wallet account and 20 Chinese categories
  /// exist (idempotent). Safe to call on entering local-only mode.
  Future<void> ensureV5Defaults() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      _memoryAccounts.putIfAbsent(
        defaultWechatAccountId,
        () => {
          'id': defaultWechatAccountId,
          'name': defaultWechatAccountName,
          'balance': '0.00',
          'currency': 'CNY',
          'classification': 'asset',
          'account_type': 'depository',
          'synced_at': DateTime.now().toIso8601String(),
        },
      );
      return;
    }
    final db = await database;
    await _seedV5Defaults(db);
  }

  // Transaction CRUD operations
  Future<String> insertTransaction(Map<String, dynamic> transaction) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final localId = transaction['local_id'] as String;
      if (_memoryTransactions.containsKey(localId)) {
        throw StateError('Duplicate local_id in transactions: $localId');
      }
      _memoryTransactions[localId] = Map<String, dynamic>.from(transaction);
      return localId;
    }
    final db = await database;
    _log.debug('DatabaseHelper', 'Inserting transaction into local database');
    // ConflictAlgorithm.abort is mandatory: ConflictAlgorithm.replace deletes
    // and recreates rows, wiping user_modified_mask and manual edits.
    await db.insert(
      'transactions',
      transaction,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    _log.debug('DatabaseHelper', 'Transaction inserted successfully');
    return transaction['local_id'] as String;
  }

  Future<List<Map<String, dynamic>>> getTransactions(
      {String? accountId}) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final results = _memoryTransactions.values
          .where((transaction) {
            final storedAccountId = transaction['account_id'] as String?;
            return accountId == null || storedAccountId == accountId;
          })
          .map((transaction) => Map<String, dynamic>.from(transaction))
          .toList();
      results.sort((a, b) {
        final dateCompare =
            _compareDesc(a['date'] as String?, b['date'] as String?);
        if (dateCompare != 0) return dateCompare;
        final occurredCompare = _compareDesc(
            a['occurred_at'] as String?, b['occurred_at'] as String?);
        if (occurredCompare != 0) return occurredCompare;
        return _compareDesc(
            a['created_at'] as String?, b['created_at'] as String?);
      });
      return results;
    }
    final db = await database;

    if (accountId != null) {
      _log.debug('DatabaseHelper', 'Querying scoped transactions');
      final results = await db.query(
        'transactions',
        where: 'account_id = ?',
        whereArgs: [accountId],
        orderBy: 'date DESC, occurred_at DESC, created_at DESC',
      );
      _log.debug('DatabaseHelper', 'Query returned ${results.length} results');
      return results;
    } else {
      _log.debug('DatabaseHelper', 'Querying ALL transactions');
      final results = await db.query(
        'transactions',
        orderBy: 'date DESC, occurred_at DESC, created_at DESC',
      );
      _log.debug('DatabaseHelper', 'Query returned ${results.length} results');
      return results;
    }
  }

  Future<Map<String, dynamic>?> getTransactionByLocalId(String localId) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final transaction = _memoryTransactions[localId];
      return transaction != null
          ? Map<String, dynamic>.from(transaction)
          : null;
    }
    final db = await database;
    final results = await db.query(
      'transactions',
      where: 'local_id = ?',
      whereArgs: [localId],
      limit: 1,
    );

    return results.isNotEmpty ? results.first : null;
  }

  Future<Map<String, dynamic>?> getTransactionByServerId(
      String serverId) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      for (final transaction in _memoryTransactions.values) {
        if (transaction['server_id'] == serverId) {
          return Map<String, dynamic>.from(transaction);
        }
      }
      return null;
    }
    final db = await database;
    final results = await db.query(
      'transactions',
      where: 'server_id = ?',
      whereArgs: [serverId],
      limit: 1,
    );

    return results.isNotEmpty ? results.first : null;
  }

  Future<List<Map<String, dynamic>>> getPendingTransactions() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final results = _memoryTransactions.values
          .where((transaction) => transaction['sync_status'] == 'pending')
          .map((transaction) => Map<String, dynamic>.from(transaction))
          .toList();
      results.sort(
        (a, b) =>
            _compareAsc(a['created_at'] as String?, b['created_at'] as String?),
      );
      return results;
    }
    final db = await database;
    return await db.query(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
      orderBy: 'created_at ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getPendingDeletes() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final results = _memoryTransactions.values
          .where(
              (transaction) => transaction['sync_status'] == 'pending_delete')
          .map((transaction) => Map<String, dynamic>.from(transaction))
          .toList();
      results.sort(
        (a, b) =>
            _compareAsc(a['updated_at'] as String?, b['updated_at'] as String?),
      );
      return results;
    }
    final db = await database;
    return await db.query(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['pending_delete'],
      orderBy: 'updated_at ASC',
    );
  }

  Future<int> updateTransaction(
      String localId, Map<String, dynamic> transaction) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      if (!_memoryTransactions.containsKey(localId)) {
        return 0;
      }
      final updated = Map<String, dynamic>.from(transaction);
      updated['local_id'] = localId;
      _memoryTransactions[localId] = updated;
      return 1;
    }
    final db = await database;
    return await db.update(
      'transactions',
      transaction,
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<int> deleteTransaction(String localId) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      return _memoryTransactions.remove(localId) != null ? 1 : 0;
    }
    final db = await database;
    return await db.delete(
      'transactions',
      where: 'local_id = ?',
      whereArgs: [localId],
    );
  }

  Future<int> deleteTransactionByServerId(String serverId) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      String? localIdToRemove;
      for (final entry in _memoryTransactions.entries) {
        if (entry.value['server_id'] == serverId) {
          localIdToRemove = entry.key;
          break;
        }
      }
      if (localIdToRemove == null) return 0;
      _memoryTransactions.remove(localIdToRemove);
      return 1;
    }
    final db = await database;
    return await db.delete(
      'transactions',
      where: 'server_id = ?',
      whereArgs: [serverId],
    );
  }

  Future<void> clearTransactions() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      _memoryTransactions.clear();
      return;
    }
    final db = await database;
    await db.delete('transactions');
  }

  Future<void> clearSyncedTransactions() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final keysToRemove = _memoryTransactions.entries
          .where((entry) => entry.value['sync_status'] == 'synced')
          .map((entry) => entry.key)
          .toList();
      for (final key in keysToRemove) {
        _memoryTransactions.remove(key);
      }
      return;
    }
    final db = await database;
    _log.debug('DatabaseHelper',
        'Clearing only synced transactions, keeping pending/failed/local_only');
    await db.delete(
      'transactions',
      where: 'sync_status = ?',
      whereArgs: ['synced'],
    );
  }

  // Account CRUD operations (for caching & local accounts)
  Future<void> insertAccount(Map<String, dynamic> account) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final id = account['id'] as String;
      _memoryAccounts[id] = Map<String, dynamic>.from(account);
      return;
    }
    final db = await database;
    await db.insert(
      'accounts',
      account,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertAccounts(List<Map<String, dynamic>> accounts) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      for (final account in accounts) {
        final id = account['id'] as String;
        _memoryAccounts[id] = Map<String, dynamic>.from(account);
      }
      return;
    }
    final db = await database;
    final batch = db.batch();

    for (final account in accounts) {
      batch.insert(
        'accounts',
        account,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Map<String, dynamic>>> getAccounts() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final results = _memoryAccounts.values
          .map((account) => Map<String, dynamic>.from(account))
          .toList();
      results.sort(
        (a, b) => _compareAsc(a['name'] as String?, b['name'] as String?),
      );
      return results;
    }
    final db = await database;
    return await db.query('accounts', orderBy: 'name ASC');
  }

  Future<Map<String, dynamic>?> getAccountById(String id) async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      final account = _memoryAccounts[id];
      return account != null ? Map<String, dynamic>.from(account) : null;
    }
    final db = await database;
    final results = await db.query(
      'accounts',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );

    return results.isNotEmpty ? results.first : null;
  }

  Future<void> clearAccounts() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      _memoryAccounts.clear();
      return;
    }
    final db = await database;
    await db.delete('accounts');
  }

  // Utility methods
  Future<void> clearAllData() async {
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      _memoryTransactions.clear();
      _memoryAccounts.clear();
      return;
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('import_batches');
      await txn.delete('merchant_rules');
      await txn.delete('accounts');
    });
  }

  Future<void> close() async {
    if (_overrideDatabase != null) {
      await _overrideDatabase!.close();
      _overrideDatabase = null;
      return;
    }
    if (_useInMemoryStore) {
      _ensureWebStoreReady();
      _memoryTransactions.clear();
      _memoryAccounts.clear();
      return;
    }
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
