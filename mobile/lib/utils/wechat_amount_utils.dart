/// Pure integer-cents amount parser and formatter for WeChat bills and
/// SQLite v4->v5 migration backfill. Never uses IEEE-754 `double` for storage
/// or summation.
class WechatAmountUtils {
  WechatAmountUtils._();

  static final RegExp _wechatFormat = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$');
  static final RegExp _legacyDecimalFormat = RegExp(r'^(\d+)(?:\.(\d+))?$');

  /// Parses a WeChat bill amount string (e.g. `"¥19.99"`, `"￥1,280.50"`,
  /// `"0.01"`, `"18.9"`, `"0.00"`) into non-negative integer cents.
  ///
  /// Returns `null` when [raw] is empty, non-numeric, negative, exceeds 2
  /// decimal places, or overflows safe bounds.
  static int? parseWechatAmountCents(String raw) {
    var text = _normalizeWhitespaceAndDashes(raw);
    if (text.isEmpty || text == '/' || text == '--') {
      return null;
    }

    // Negative amounts are invalid in WeChat bill positive-amount columns
    // (direction comes from the `收/支` column).
    if (text.contains('-') ||
        (text.startsWith('(') && text.endsWith(')'))) {
      return null;
    }

    // Strip currency symbols, thousands separators, spaces and leading '+'.
    text = text
        .replaceAll('¥', '')
        .replaceAll('￥', '')
        .replaceAll(',', '')
        .replaceAll(RegExp(r'\s+'), '');
    if (text.startsWith('+')) {
      text = text.substring(1);
    }

    final match = _wechatFormat.firstMatch(text);
    if (match == null) {
      return null;
    }

    final wholeStr = match.group(1)!;
    final fracStr = match.group(2) ?? '';
    return _combineDigitsToCents(wholeStr, fracStr, roundExtraDecimals: false);
  }

  /// Parses a legacy v4 `amount_decimal` or `amount` string into non-negative
  /// integer cents (`.abs()`), supporting Sure API signed strings such as
  /// `"-12500.00"` or currency-prefixed strings such as `"¥25.50"`.
  ///
  /// Returns `null` when [raw] cannot be parsed as a valid decimal number.
  static int? parseLegacyBackfillCents(String? raw) {
    if (raw == null) return null;
    var text = _normalizeWhitespaceAndDashes(raw);
    if (text.isEmpty || text == '/' || text == '--') {
      return null;
    }

    // Strip accounting parentheses and sign to compute absolute magnitude.
    if (text.startsWith('(') && text.endsWith(')')) {
      text = text.substring(1, text.length - 1).trim();
    }
    text = text
        .replaceAll(RegExp(r'^[-+]+'), '')
        .replaceAll(RegExp(r'[¥￥$€£,\s]'), '');
    if (text.startsWith('-')) {
      text = text.substring(1);
    }

    final match = _legacyDecimalFormat.firstMatch(text);
    if (match == null) {
      return null;
    }

    final wholeStr = match.group(1)!;
    final fracStr = match.group(2) ?? '';
    return _combineDigitsToCents(wholeStr, fracStr, roundExtraDecimals: true);
  }

  /// Formats non-negative [cents] as a plain 2-decimal string (e.g. `1890` -> `'18.90'`).
  static String formatCentsPlain(int cents) {
    final absCents = cents < 0 ? -cents : cents;
    final whole = absCents ~/ 100;
    final frac = (absCents % 100).toString().padLeft(2, '0');
    return '$whole.$frac';
  }

  /// Formats [cents] as a signed Sure API `amount_decimal` string
  /// (`positive = expense`, `negative = income`).
  static String formatAmountDecimal({
    required int cents,
    required String nature,
  }) {
    final plain = formatCentsPlain(cents);
    if (cents == 0) return '0.00';
    return nature == 'income' ? '-$plain' : plain;
  }

  /// Formats non-negative [cents] for Chinese display (e.g. `1250000` -> `'¥12,500.00'`).
  static String formatCentsCurrency(
    int cents, {
    bool withCommas = true,
    String symbol = '¥',
  }) {
    final absCents = cents < 0 ? -cents : cents;
    final whole = absCents ~/ 100;
    final frac = (absCents % 100).toString().padLeft(2, '0');
    final wholeStr = withCommas ? _insertCommas(whole.toString()) : '$whole';
    final prefix = cents < 0 ? '-$symbol' : symbol;
    return '$prefix$wholeStr.$frac';
  }

  static String _normalizeWhitespaceAndDashes(String input) {
    return input
        .replaceAll('\u00A0', ' ')
        .replaceAll('\u3000', ' ')
        .replaceAll('\u2212', '-')
        .replaceAll('\u2012', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2014', '-')
        .trim();
  }

  static int? _combineDigitsToCents(
    String wholeStr,
    String fracStr, {
    required bool roundExtraDecimals,
  }) {
    final trimmedWhole = wholeStr.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (trimmedWhole.length > 13) {
      return null;
    }

    final whole = int.tryParse(trimmedWhole.isEmpty ? '0' : trimmedWhole);
    if (whole == null) return null;

    var cents = 0;
    if (fracStr.isEmpty) {
      cents = 0;
    } else if (fracStr.length == 1) {
      cents = int.parse(fracStr) * 10;
    } else if (fracStr.length == 2) {
      cents = int.parse(fracStr);
    } else {
      if (!roundExtraDecimals) {
        return null;
      }
      cents = int.parse(fracStr.substring(0, 2));
      final thirdDigit = int.parse(fracStr[2]);
      if (thirdDigit >= 5) {
        cents += 1;
      }
    }

    return whole * 100 + cents;
  }

  static String _insertCommas(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    var count = 0;
    for (var i = digits.length - 1; i >= 0; i--) {
      if (count > 0 && count % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
      count++;
    }
    return buffer.toString().split('').reversed.join();
  }
}
