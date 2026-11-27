import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chinese_codec/chinese_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/wechat_bill_models.dart';
import 'package:sure_mobile/services/wechat_bill_parser.dart';

File _fixtureFile(String name) =>
    File('../../docs/module1/fixtures/$name');

void main() {
  group('T01: WeChat CSV encoding detection', () {
    test('parses UTF-8 BOM, UTF-8 without BOM, and GB18030 identically',
        () async {
      final bomBytes = await _fixtureFile('wechat_utf8_bom.csv').readAsBytes();
      final noBomBytes =
          await _fixtureFile('wechat_utf8_nobom.csv').readAsBytes();
      final gbBytes = await _fixtureFile('wechat_gb18030.csv').readAsBytes();

      // Verify fixture invariant: strict UTF-8 MUST fail on GB18030 bytes.
      expect(
        () => utf8.decode(gbBytes, allowMalformed: false),
        throwsFormatException,
      );

      final resBom = await WechatBillParser.parseWechatBill(
        bytes: bomBytes,
        fileName: 'wechat_utf8_bom.csv',
      );
      final resNoBom = await WechatBillParser.parseWechatBill(
        bytes: noBomBytes,
        fileName: 'wechat_utf8_nobom.csv',
      );
      final resGb = await WechatBillParser.parseWechatBill(
        bytes: gbBytes,
        fileName: 'wechat_gb18030.csv',
      );

      expect(resBom.fileEncoding, 'utf-8-bom');
      expect(resNoBom.fileEncoding, 'utf-8');
      expect(resGb.fileEncoding, 'gb18030');

      for (final res in [resBom, resNoBom, resGb]) {
        expect(res.fileType, 'csv');
        expect(res.totalRows, 16);
        expect(res.rows, hasLength(12));
        expect(res.zeroRows, hasLength(1));
        expect(res.errorItems, hasLength(2));
        expect(res.skippedInTransitItems, hasLength(1));
        expect(res.rows.first.rawCounterparty, '瑞幸咖啡（科技园店）');
        expect(res.rows.first.amountCents, 1990);
      }

      // Row payloads across all three encodings are byte-decoded identically.
      expect(
        resGb.rows.map((r) => '${r.externalId}:${r.amountCents}:${r.displayName}').toList(),
        resBom.rows.map((r) => '${r.externalId}:${r.amountCents}:${r.displayName}').toList(),
      );
    });

    test('decodes GB18030 rare CJK characters and currency symbol cleanly', () {
      const csvText = '微信支付账单明细\r\n'
          '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-26 10:00:00,商户消费,䶮记茶楼,招牌茶点,支出,¥88.50,零钱,支付成功,4200002381920192837465194109,/,/\r\n';
      final bytes = Uint8List.fromList(gb18030.encode(csvText));

      final res = WechatBillParser.parseWechatBillSync(
        bytes: bytes,
        fileName: 'rare_gb18030.csv',
      );

      expect(res.fileEncoding, 'gb18030');
      expect(res.rows, hasLength(1));
      expect(res.rows.single.rawCounterparty, '䶮记茶楼');
      expect(res.rows.single.amountCents, 8850);
    });

    test('throws explicit error when header cannot be found', () {
      final invalidBytes = Uint8List.fromList(
        utf8.encode('列1,列2,列3\r\n1,2,3\r\n4,5,6\r\n'),
      );
      expect(
        () => WechatBillParser.parseWechatBillSync(
          bytes: invalidBytes,
          fileName: 'bad.csv',
        ),
        throwsA(
          isA<WechatParseException>().having(
            (e) => e.code,
            'code',
            WechatParseErrorCode.headerNotFound,
          ),
        ),
      );
    });
  });
}
