import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/models/wechat_bill_models.dart';
import 'package:sure_mobile/services/wechat_bill_parser.dart';

Uint8List _buildSyntheticXlsx({
  required String sheetZipPath,
  required String workbookRelsTarget,
  required String sharedStringsXml,
  required String sheetXml,
}) {
  final archive = Archive();

  void addStr(String path, String content) {
    final data = utf8.encode(content);
    archive.addFile(ArchiveFile.bytes(path, data));
  }

  addStr(
    '[Content_Types].xml',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '</Types>',
  );
  addStr(
    '_rels/.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
        '</Relationships>',
  );
  addStr(
    'xl/workbook.xml',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="账单" sheetId="1" r:id="rId1"/></sheets>'
        '</workbook>',
  );
  addStr(
    'xl/_rels/workbook.xml.rels',
    '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="$workbookRelsTarget"/>'
        '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>'
        '</Relationships>',
  );
  addStr('xl/sharedStrings.xml', sharedStringsXml);
  addStr(sheetZipPath, sheetXml);

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('T02: Preamble skipping, error row numbers, and zero-amount rows', () {
    test('skips 16-row preamble, reports exact error rowNumbers, routes 0.00 to zeroRows', () {
      final lines = <String>[
        '微信支付账单明细', // 1
        '微信昵称：[测试]', // 2
        '起始时间：[2026-11-01 00:00:00] 终止时间：[2026-11-30 23:59:59]', // 3
        '导出类型：[全部]', // 4
        '导出时间：[2026-11-26 12:00:00]', // 5
        '', // 6
        '共 10 笔记录', // 7
        '收入：1 笔 100.00 元', // 8
        '支出：9 笔 200.00 元', // 9
        '中性交易：0 笔 0.00 元', // 10
        '', // 11
        '注：', // 12
        '1. 说明A', // 13
        '2. 说明B', // 14
        '', // 15
        '----------------------微信支付账单明细列表--------------------', // 16
        '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注', // 17
        '2026-11-01 08:00:00,商户消费,瑞幸咖啡,拿铁,支出,¥18.90,零钱,支付成功,4200002381920192837465194101,/,/', // 18
        '2026-11-02 08:00:00,商户消费,美宜佳,矿泉水,支出,¥3.00,零钱,支付成功,4200002381920192837465194102,/,/', // 19
        '2026-11-03 08:00:00,商户消费,滴滴出行,快车,支出,¥25.00,零钱,支付成功,4200002381920192837465194103,/,/', // 20
        '2026-11-04 08:00:00,商户消费,京东商城,书籍,支出,¥55.00,零钱,支付成功,4200002381920192837465194104,/,/', // 21
        '2026-11-05 08:00:00,商户消费,未知商户,商品,支出,--,零钱,支付成功,4200002381920192837465194105,/,/', // 22: amount error
        'invalid,商户消费,未知商户,商品,支出,¥10.00,零钱,支付成功,4200002381920192837465194106,/,/', // 23: date error
        '2026-11-06 08:00:00,商户消费,某测试商户,零元活动,支出,¥0.00,零钱,支付成功,4200002381920192837465194107,/,/', // 24: zero amount
      ];

      final result = WechatBillParser.parseWechatBillSync(
        bytes: Uint8List.fromList(utf8.encode('${lines.join('\r\n')}\r\n')),
        fileName: 't02.csv',
      );

      expect(result.rows, hasLength(4));
      expect(result.errorItems.map((e) => e.rowNumber).toList(), [22, 23]);
      expect(result.zeroRows, hasLength(1));
      expect(result.zeroRows.single.rowNumber, 24);
      expect(result.zeroRows.single.amountCents, 0);
    });
  });

  group('T03: 28+ digit transaction IDs & OOXML traps', () {
    test('preserves escaped CSV IDs and flags >=10 trailing zero truncation', () {
      const csv = '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n'
          '2026-11-26 08:00:00,商户消费,瑞幸咖啡,拿铁,支出,¥18.90,零钱,支付成功,"\t4200002381920192837465194102",/,/\r\n'
          '2026-11-26 09:00:00,商户消费,星巴克,美式,支出,¥30.00,零钱,支付成功,="4200002381920192837465194103",/,/\r\n'
          '2026-11-26 10:00:00,商户消费,某商户,商品,支出,¥10.00,零钱,支付成功,4200002381920190000000000000,/,/\r\n';

      final res = WechatBillParser.parseWechatBillSync(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 't03_csv.csv',
      );

      expect(res.rows, hasLength(2));
      expect(res.rows[0].externalId, '4200002381920192837465194102');
      expect(res.rows[1].externalId, '4200002381920192837465194103');

      expect(res.errorItems, hasLength(1));
      expect(res.errorItems.single.rowNumber, 4);
      expect(res.errorItems.single.reimportGuidance, contains('请回微信重新导出原始账单'));
    });

    test('parses wechat_traps.xlsx handling all 3 OOXML traps', () async {
      final xlsxBytes = await File('../../docs/module1/fixtures/wechat_traps.xlsx')
          .readAsBytes();
      final res = await WechatBillParser.parseWechatBill(
        bytes: xlsxBytes,
        fileName: 'wechat_traps.xlsx',
      );

      expect(res.fileType, 'xlsx');
      expect(res.fileEncoding, 'xlsx-utf8');
      expect(res.rows, hasLength(2));
      expect(res.rows[0].productDesc, '生椰拿铁');
      expect(res.rows[0].externalId, '4200002381202610031231050001');
      expect(res.rows[1].productDesc, isNull);
      expect(res.rows[1].paymentMethod, isNull);
      expect(res.rows[1].externalId, '4200002381202610050912440002');
      expect(res.errorItems, hasLength(1));
      expect(res.errorItems.single.rowNumber, 4);
      expect(res.errorItems.single.reimportGuidance, contains('请回微信重新导出原始账单'));
    });

    test('handles workbook->sheet2.xml, inlineStr rich text skipping <rPh>, sparse r="I20", and Excel serial date', () {
      const sharedXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="15" uniqueCount="15">'
          '<si><t>交易时间</t></si>' // 0
          '<si><t>交易类型</t></si>' // 1
          '<si><t>交易对方</t></si>' // 2
          '<si><t>商品</t></si>' // 3
          '<si><t>收/支</t></si>' // 4
          '<si><t>金额(元)</t></si>' // 5
          '<si><t>支付方式</t></si>' // 6
          '<si><t>当前状态</t></si>' // 7
          '<si><t>交易单号</t></si>' // 8
          '<si><t>商户消费</t></si>' // 9
          '<si><r><t>瑞幸</t></r><r><t>咖啡</t></r><rPh sb="0" eb="1"><t>rui xing</t></rPh></si>' // 10
          '<si><t>支出</t></si>' // 11
          '<si><t>¥18.90</t></si>' // 12
          '<si><t>支付成功</t></si>' // 13
          '<si><t>2026-11-26 09:00:00</t></si>' // 14
          '</sst>';

      const sheetXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
          '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
          '<sheetData>'
          '<row r="1">'
          '<c r="A1" t="s"><v>0</v></c>'
          '<c r="B1" t="s"><v>1</v></c>'
          '<c r="C1" t="s"><v>2</v></c>'
          '<c r="D1" t="s"><v>3</v></c>'
          '<c r="E1" t="s"><v>4</v></c>'
          '<c r="F1" t="s"><v>5</v></c>'
          '<c r="G1" t="s"><v>6</v></c>'
          '<c r="H1" t="s"><v>7</v></c>'
          '<c r="I1" t="s"><v>8</v></c>'
          '</row>'
          '<row r="20">'
          '<c r="A20"><v>46352.3627</v></c>'
          '<c r="B20" t="s"><v>9</v></c>'
          '<c r="C20" t="s"><v>10</v></c>'
          '<c r="D20" t="inlineStr"><is><r><t>生椰</t></r><r><t>拿铁</t></r><rPh sb="0" eb="1"><t>sheng ye</t></rPh></is></c>'
          '<c r="E20" t="s"><v>11</v></c>'
          '<c r="F20" t="s"><v>12</v></c>'
          '<c r="H20" t="s"><v>13</v></c>'
          '<c r="I20"><v>4200002381920192837465194199</v></c>'
          '</row>'
          '<row r="21">'
          '<c r="A21" t="s"><v>14</v></c>'
          '<c r="B21" t="s"><v>9</v></c>'
          '<c r="C21" t="s"><v>10</v></c>'
          '<c r="E21" t="s"><v>11</v></c>'
          '<c r="F21" t="s"><v>12</v></c>'
          '<c r="H21" t="s"><v>13</v></c>'
          '<c r="I21"><v>4.20000238E+27</v></c>'
          '</row>'
          '</sheetData>'
          '</worksheet>';

      final xlsxBytes = _buildSyntheticXlsx(
        sheetZipPath: 'xl/worksheets/sheet2.xml',
        workbookRelsTarget: '/xl/worksheets/sheet2.xml',
        sharedStringsXml: sharedXml,
        sheetXml: sheetXml,
      );

      final res = WechatBillParser.parseWechatBillSync(
        bytes: xlsxBytes,
        fileName: 'traps_inline.xlsx',
      );

      expect(res.rows, hasLength(1));
      expect(res.rows.single.rowNumber, 20);
      expect(res.rows.single.date, '2026-11-26');
      expect(res.rows.single.rawCounterparty, '瑞幸咖啡');
      expect(res.rows.single.productDesc, '生椰拿铁');
      expect(res.rows.single.paymentMethod, isNull);
      expect(res.rows.single.externalId, '4200002381920192837465194199');

      expect(res.errorItems, hasLength(1));
      expect(res.errorItems.single.rowNumber, 21);
      expect(res.errorItems.single.reimportGuidance, contains('请回微信重新导出原始账单'));
    });

    test('rejects legacy .xls and encrypted files cleanly', () {
      final legacyXls = Uint8List.fromList([
        0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1,
        0, 0, 0, 0, 0, 0, 0, 0,
      ]);
      expect(
        () => WechatBillParser.parseWechatBillSync(
          bytes: legacyXls,
          fileName: 'old.xls',
        ),
        throwsA(
          isA<WechatParseException>().having(
            (e) => e.code,
            'code',
            WechatParseErrorCode.legacyXlsNotSupported,
          ),
        ),
      );
      expect(
        () => WechatBillParser.parseWechatBillSync(
          bytes: legacyXls,
          fileName: 'protected.xlsx',
        ),
        throwsA(
          isA<WechatParseException>().having(
            (e) => e.code,
            'code',
            WechatParseErrorCode.encryptedFileNotSupported,
          ),
        ),
      );
    });
  });
}
