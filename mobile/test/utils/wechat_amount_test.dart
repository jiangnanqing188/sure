import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/utils/wechat_amount_utils.dart';

void main() {
  group('T04: WechatAmountUtils integer-cents parsing & formatting', () {
    test('parses valid WeChat amounts into exact integer cents', () {
      expect(WechatAmountUtils.parseWechatAmountCents('¥19.99'), 1999);
      expect(WechatAmountUtils.parseWechatAmountCents('￥1,280.50'), 128050);
      expect(WechatAmountUtils.parseWechatAmountCents('0.01'), 1);
      expect(WechatAmountUtils.parseWechatAmountCents('18.9'), 1890);
      expect(WechatAmountUtils.parseWechatAmountCents('0.00'), 0);
      expect(WechatAmountUtils.parseWechatAmountCents('¥6,899.00'), 689900);
      expect(WechatAmountUtils.parseWechatAmountCents('100'), 10000);
      expect(WechatAmountUtils.parseWechatAmountCents('+¥50.00'), 5000);
    });

    test('rejects negative, malformed, or over-precision amounts', () {
      expect(WechatAmountUtils.parseWechatAmountCents('-59.00'), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents('(59.00)'), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents('--'), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents('/'), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents(''), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents('18.123'), isNull);
      expect(WechatAmountUtils.parseWechatAmountCents('1.2e5'), isNull);
    });

    test('legacy backfill takes absolute value safely without double loss', () {
      expect(WechatAmountUtils.parseLegacyBackfillCents('¥25.50'), 2550);
      expect(WechatAmountUtils.parseLegacyBackfillCents('-12500.00'), 1250000);
      expect(WechatAmountUtils.parseLegacyBackfillCents('100.1250'), 10013);
      expect(WechatAmountUtils.parseLegacyBackfillCents(null), isNull);
      expect(WechatAmountUtils.parseLegacyBackfillCents('invalid'), isNull);
    });

    test('formats cents cleanly', () {
      expect(WechatAmountUtils.formatCentsPlain(1890), '18.90');
      expect(WechatAmountUtils.formatCentsPlain(1), '0.01');
      expect(
        WechatAmountUtils.formatAmountDecimal(cents: 1250000, nature: 'income'),
        '-12500.00',
      );
      expect(
        WechatAmountUtils.formatAmountDecimal(cents: 1890, nature: 'expense'),
        '18.90',
      );
      expect(WechatAmountUtils.formatCentsCurrency(1250000), '¥12,500.00');
    });
  });
}
