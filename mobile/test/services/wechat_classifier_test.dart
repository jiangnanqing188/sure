import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/services/chinese_keyword_classifier.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/merchant_normalizer.dart';
import 'package:sure_mobile/services/refund_matcher.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('T09: MerchantNormalizer, ChineseKeywordClassifier, RefundMatcher, and DO UPDATE rule persistence', () {
    test('normalizes bilingual aliases and preserves core store nouns', () {
      expect(MerchantNormalizer.normalize('LUCKIN COFFEE（科技园二店）'), '瑞幸咖啡');
      expect(MerchantNormalizer.normalize('瑞幸咖啡（深圳科技园二店）'), '瑞幸咖啡');
      expect(MerchantNormalizer.normalize('好邻居便利店（望京店）'), '好邻居便利店');
      expect(MerchantNormalizer.normalize('好邻居便利店'), '好邻居便利店');
      expect(MerchantNormalizer.normalize('美团外卖-商家10294'), '美团外卖');
      expect(MerchantNormalizer.normalize('/'), isNull);
      expect(MerchantNormalizer.normalize(''), isNull);
    });

    test('keyword dictionary handles exclusions and unmatched refunds', () {
      final pharmacy = ChineseKeywordClassifier.classify(
        nature: 'expense',
        isInternalTransfer: false,
        isRefund: false,
        normalizedMerchant: '美团买药',
        rawCounterparty: '美团买药',
        productDesc: '感冒灵',
      );
      expect(pharmacy.categoryId, 'cat_exp_health');

      final unmatchedRefund = ChineseKeywordClassifier.classify(
        nature: 'income',
        isInternalTransfer: false,
        isRefund: true,
        normalizedMerchant: '瑞幸咖啡',
        rawCounterparty: '瑞幸咖啡',
      );
      expect(unmatchedRefund.categoryId, LocalCategory.refundOffsetCategoryId);
    });

    test('RefundMatcher picks closest-in-time candidate and enforces remaining refundable balance', () {
      final candidates = [
        RefundExpenseCandidate(
          refId: 'EXP_OLDER',
          occurredAt: DateTime(2026, 11, 1, 10, 0),
          createdAtIso: '2026-11-01T10:00:00',
          amountCents: 10000,
          normalizedMerchant: '瑞幸咖啡',
          categoryId: 'cat_exp_dining',
          categoryName: '餐饮美食',
          classifySource: 'keyword_rule',
        ),
        RefundExpenseCandidate(
          refId: 'EXP_NEWER',
          occurredAt: DateTime(2026, 11, 5, 10, 0),
          createdAtIso: '2026-11-05T10:00:00',
          amountCents: 10000,
          normalizedMerchant: '瑞幸咖啡',
          categoryId: 'cat_exp_entertainment',
          categoryName: '休闲娱乐',
          classifySource: 'merchant_rule',
        ),
      ];
      final remaining = {'EXP_OLDER': 10000, 'EXP_NEWER': 10000};

      // ③ Same merchant 11-01 and 11-05 ¥100 -> 11-06 ¥100 refund picks 11-05!
      final match1 = RefundMatcher.matchAndAllocate(
        refund: RefundMatchRequest(
          occurredAt: DateTime(2026, 11, 6, 10, 0),
          amountCents: 10000,
          normalizedMerchant: '瑞幸咖啡',
        ),
        candidates: candidates,
        remainingRefundableByRefId: remaining,
      );
      expect(match1, isNotNull);
      expect(match1!.refundRefId, 'EXP_NEWER');
      expect(remaining['EXP_NEWER'], 0);

      // ④ Single ¥100 expense with two ¥60 partial refunds -> 1st links, 2nd rejected (40 < 60).
      final partialCandidates = [
        RefundExpenseCandidate(
          refId: 'EXP_PARTIAL',
          occurredAt: DateTime(2026, 11, 10, 10, 0),
          createdAtIso: '2026-11-10T10:00:00',
          amountCents: 10000,
          normalizedMerchant: '某商城',
          merchantOrderId: 'M_100',
          categoryId: 'cat_exp_shopping',
          categoryName: '日常购物',
          classifySource: 'keyword_rule',
        ),
      ];
      final partialRemaining = {'EXP_PARTIAL': 10000};

      final first60 = RefundMatcher.matchAndAllocate(
        refund: RefundMatchRequest(
          occurredAt: DateTime(2026, 11, 11, 10, 0),
          amountCents: 6000,
          normalizedMerchant: '某商城',
          merchantOrderId: 'M_100',
        ),
        candidates: partialCandidates,
        remainingRefundableByRefId: partialRemaining,
      );
      expect(first60, isNotNull);
      expect(first60!.refundRefId, 'EXP_PARTIAL');
      expect(partialRemaining['EXP_PARTIAL'], 4000);

      final second60 = RefundMatcher.matchAndAllocate(
        refund: RefundMatchRequest(
          occurredAt: DateTime(2026, 11, 12, 10, 0),
          amountCents: 6000,
          normalizedMerchant: '某商城',
          merchantOrderId: 'M_100',
        ),
        candidates: partialCandidates,
        remainingRefundableByRefId: partialRemaining,
      );
      expect(second60, isNull);
    });

    test('DO UPDATE preserves existing merchant_rules id, created_at, and hit_count, and unmatched refund falls back to cat_spec_refund',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('sure_m1_cls_');
      final dbHelper = DatabaseHelper.isolated();
      addTearDown(() async {
        await dbHelper.close();
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final db = await dbHelper.openAtPathForTest(
        p.join(tempDir.path, 'test.db'),
        factory: databaseFactoryFfi,
      );
      final importService = WechatImportService(dbHelper: dbHelper);

      // Pre-seed a merchant rule with hit_count=5 and a known created_at.
      const originalRuleId = 'rule_luckin_fixed';
      const originalCreatedAt = '2026-10-01T08:00:00.000';
      await db.insert('merchant_rules', {
        'id': originalRuleId,
        'normalized_merchant': '瑞幸咖啡',
        'raw_merchant_sample': '瑞幸咖啡(旧店)',
        'direction': 'expense',
        'category_id': 'cat_exp_dining',
        'match_type': 'exact',
        'priority': 100,
        'hit_count': 5,
        'last_hit_at': null,
        'source': 'user',
        'is_enabled': 1,
        'created_at': originalCreatedAt,
        'updated_at': originalCreatedAt,
      });

      // Import a Luckin purchase + an unmatched refund.
      const csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-26 08:00:00,商户消费,LUCKIN COFFEE（科技园二店）,拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465193001,/,/\r\n'
          '2026-11-26 09:00:00,商户消费退款,神秘无历史商户,订单退款-UNKNOWN,收入,¥99.00,零钱,已退回,5000001234920192837465193002,/,/\r\n';
      final preview = await importService.buildPreview(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'cls.csv',
      );
      expect(preview.newRecordItems.single.classifySource, 'merchant_rule');
      expect(preview.newRefundItems.single.categoryId,
          LocalCategory.refundOffsetCategoryId);
      expect(preview.newRefundItems.single.refundRefId, isNull);

      await importService.commitImportBatch(preview);

      // hit_count incremented from 5 -> 6 upon commit.
      final ruleRowsAfterCommit = await db.query(
        'merchant_rules',
        where: 'id = ?',
        whereArgs: [originalRuleId],
      );
      expect(ruleRowsAfterCommit.single['hit_count'], 6);

      // User manually edits category and checks "remember merchant" -> DO UPDATE!
      final txRows = await dbHelper.getTransactions();
      final luckinTx = txRows.firstWhere(
        (r) => r['external_id'] == '4200002381920192837465193001',
      );
      final categories = await importService.getLocalCategories();
      final appCat = categories.firstWhere((c) => c.id == 'cat_exp_entertainment');

      await importService.updateTransactionCategoryAndDetails(
        localId: luckinTx['local_id'] as String,
        newCategory: appCat,
        rememberMerchant: true,
      );

      final updatedRuleRows = await db.query(
        'merchant_rules',
        where: 'normalized_merchant = ?',
        whereArgs: ['瑞幸咖啡'],
      );
      expect(updatedRuleRows, hasLength(1));
      expect(updatedRuleRows.single['id'], originalRuleId);
      expect(updatedRuleRows.single['created_at'], originalCreatedAt);
      expect(updatedRuleRows.single['hit_count'], 6);
      expect(updatedRuleRows.single['category_id'], 'cat_exp_entertainment');
    });
  });
}
