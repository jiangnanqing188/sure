/// Deterministic merchant name normalizer for WeChat counterparty strings.
///
/// Converges store branches, full-width/half-width variants, channel prefixes,
/// and common bilingual brand aliases into a stable lookup key while avoiding
/// stripping core business nouns (e.g. `好邻居便利店`).
class MerchantNormalizer {
  MerchantNormalizer._();

  static const List<String> _channelPrefixes = [
    '微信支付-',
    '财付通支付-',
    '财付通-',
    '支付宝-',
    '美团订单-',
    '饿了么订单-',
    '京东支付-',
    '拼多多平台-',
  ];

  static final RegExp _trailingBracketSuffix = RegExp(
    r'\s*[\(\[](?:[^()\[\]]*(?:店|分店|广场|大厦|中心|校区|机场|站|路|街|区|市|省|小程序|旗舰|专卖|自营|特约|营业厅|支行)|[a-z0-9_-]{2,})[\)\]]\s*$',
  );

  static final RegExp _trailingBranchSuffix = RegExp(
    r'\s*[-_·]\s*(?:第?\d+分?店|\d{3,}号?店?|门店\d+|商家\d+|[\u4e00-\u9fa5]{1,6}店)\s*$',
  );

  static const Map<String, String> _brandAliases = {
    'luckin coffee': '瑞幸咖啡',
    'luckin': '瑞幸咖啡',
    'starbucks': '星巴克',
    "mcdonald's": '麦当劳',
    'mcdonalds': '麦当劳',
    '金拱门': '麦当劳',
    'kfc': '肯德基',
    'heytea': '喜茶',
    'didi': '滴滴出行',
    'familymart': '全家便利店',
    '7-eleven': '7-11便利店',
    '7eleven': '7-11便利店',
    '711': '7-11便利店',
  };

  /// Normalizes [rawCounterparty] into a deterministic merchant rule key.
  /// Returns `null` when empty or placeholder (`'/'`, `'--'`).
  static String? normalize(String? rawCounterparty) {
    if (rawCounterparty == null) return null;

    var text = _toHalfWidthAndCleanSpaces(rawCounterparty);
    if (text.isEmpty || text == '/' || text == '--' || text == '-') {
      return null;
    }

    text = text.toLowerCase();

    for (final prefix in _channelPrefixes) {
      if (text.startsWith(prefix)) {
        final candidate = text.substring(prefix.length).trim();
        if (candidate.length >= 2) {
          text = candidate;
        }
        break;
      }
    }

    // Strip up to 2 trailing store/branch suffixes, rolling back if too short.
    for (var i = 0; i < 2; i++) {
      final before = text;
      final bracketMatch = _trailingBracketSuffix.firstMatch(text);
      if (bracketMatch != null) {
        final stripped = text.substring(0, bracketMatch.start).trim();
        if (stripped.length >= 2) {
          text = stripped;
          continue;
        }
      }

      final branchMatch = _trailingBranchSuffix.firstMatch(text);
      if (branchMatch != null) {
        final stripped = text.substring(0, branchMatch.start).trim();
        if (stripped.length >= 2) {
          text = stripped;
          continue;
        }
      }

      if (text == before) break;
    }

    if (text.startsWith('百胜') && text.contains('肯德基')) {
      return '肯德基';
    }

    final aliased = _brandAliases[text];
    if (aliased != null) {
      return aliased;
    }

    return text.isEmpty ? null : text;
  }

  static String _toHalfWidthAndCleanSpaces(String input) {
    final buffer = StringBuffer();
    for (final codeUnit in input.codeUnits) {
      // Remove zero-width characters & BOM.
      if (codeUnit == 0x200B ||
          codeUnit == 0x200C ||
          codeUnit == 0x200D ||
          codeUnit == 0xFEFF) {
        continue;
      }
      if (codeUnit == 0x3000 ||
          codeUnit == 0x00A0 ||
          codeUnit == 0x0009 ||
          codeUnit == 0x000A ||
          codeUnit == 0x000D) {
        buffer.write(' ');
        continue;
      }
      if (codeUnit == 0x3010) {
        buffer.write('[');
        continue;
      }
      if (codeUnit == 0x3011) {
        buffer.write(']');
        continue;
      }
      if (codeUnit >= 0xFF01 && codeUnit <= 0xFF5E) {
        buffer.writeCharCode(codeUnit - 0xFEE0);
        continue;
      }
      buffer.writeCharCode(codeUnit);
    }
    return buffer.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
