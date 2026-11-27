import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../models/offline_transaction.dart';
import '../utils/wechat_amount_utils.dart';
import 'merchant_normalizer.dart';

/// Strict local PII scrubber and whitelist payload builder for Phase 4B AI calls.
///
/// Strips bank card numbers (13–19 digits), mainland ID card numbers (18 chars),
/// mainland mobile numbers (11 digits), 20+ char order/transaction IDs, email
/// addresses, and balance figures before anything leaves the device.
class AiPayloadSanitizer {
  AiPayloadSanitizer._();

  static const int maxMerchantLength = 60;
  static const int maxSummaryLength = 60;

  static final RegExp _emailRegex = RegExp(
    r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}',
  );

  static final RegExp _balanceRegex = RegExp(
    r'(?:(?:账户|可用|当前|卡内|活期|钱包|交易后|剩余)?(?:余额|结余|额度)|balance|bal)(?:\s*[（(][^）)\s]{1,6}[）)])?\s*[:：=为是\s]*\s*(?:[-−\uFF0D]\s*)?(?:人民币|RMB|CNY|USD|[¥￥$])?\s*[-−\uFF0D]?\d[\d,]*(?:\.\d{1,4})?\s*(?:人民币|元|块)?',
    caseSensitive: false,
  );

  static final RegExp _longOrderDigitsRegex = RegExp(r'(?<!\d)\d{20,}(?!\d)');

  static final RegExp _alphaLongOrderIdRegex = RegExp(
    r'(?<![A-Za-z0-9])[A-Za-z]{2,8}\d{14,}(?![A-Za-z0-9])',
  );

  static final RegExp _idCardRegex = RegExp(
    r'(?<!\d)\d{17}[\dXx\uFF38\uFF58](?![\dA-Za-z])',
  );

  static final RegExp _groupedCardRegex = RegExp(
    r'(?<!\d)(?:\d{4}[\s-]){3,4}\d{1,4}(?!\d)',
  );

  static final RegExp _bankCardDigitsRegex = RegExp(
    r'(?<!\d)\d{13,19}(?!\d)',
  );

  static final RegExp _mobilePhoneRegex = RegExp(
    r'(?<!\d)(?:\+?86[\s-]?)?1[3-9]\d[\s-]?\d{4}[\s-]?\d{4}(?!\d)',
  );

  /// Strips sensitive personal/financial identifiers from freeform text.
  static String scrubText(String? input) {
    if (input == null || input.trim().isEmpty) return '';

    var text = _normalizeFullWidthDigits(input);
    text = text.replaceAll(_emailRegex, ' ');
    text = text.replaceAll(_balanceRegex, ' ');
    text = text.replaceAll(_longOrderDigitsRegex, ' ');
    text = text.replaceAll(_alphaLongOrderIdRegex, ' ');
    text = text.replaceAll(_idCardRegex, ' ');
    text = text.replaceAll(_groupedCardRegex, ' ');
    text = text.replaceAll(_bankCardDigitsRegex, ' ');
    text = text.replaceAll(_mobilePhoneRegex, ' ');

    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _normalizeFullWidthDigits(String input) {
    var hasFullWidth = false;
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (code >= 0xFF10 && code <= 0xFF19) {
        hasFullWidth = true;
        break;
      }
    }
    if (!hasFullWidth) return input;
    final buffer = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if (code >= 0xFF10 && code <= 0xFF19) {
        buffer.writeCharCode(code - 0xFEE0);
      } else {
        buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }

  /// Scrubs PII first and then normalizes the counterparty into a stable
  /// merchant key, re-scrubbing after normalization as defense in depth.
  static String? sanitizeNormalizedMerchant(
    String? rawCounterparty, {
    String? fallbackName,
  }) {
    final scrubbedPrimary = scrubText(rawCounterparty);
    if (scrubbedPrimary.isNotEmpty) {
      final normalized = MerchantNormalizer.normalize(scrubbedPrimary);
      if (normalized != null) {
        final safe = scrubText(normalized);
        if (safe.isNotEmpty) return safe;
      }
    }

    final scrubbedFallback = scrubText(fallbackName);
    if (scrubbedFallback.isNotEmpty) {
      final normalizedFallback = MerchantNormalizer.normalize(scrubbedFallback);
      if (normalizedFallback != null) {
        final safe = scrubText(normalizedFallback);
        if (safe.isNotEmpty) return safe;
      }
      return scrubbedFallback;
    }

    return null;
  }

  /// Formats non-negative integer cents into either coarse privacy buckets
  /// (default) or exact yuan text (only when [sendExactAmount] is true).
  static String formatAmountHint({
    required int amountCents,
    required bool sendExactAmount,
  }) {
    final safeCents = amountCents < 0 ? 0 : amountCents;
    if (sendExactAmount) {
      return '${WechatAmountUtils.formatCentsPlain(safeCents)}元';
    }
    if (safeCents < 2000) return '0-20元';
    if (safeCents < 5000) return '20-50元';
    if (safeCents < 20000) return '50-200元';
    if (safeCents < 100000) return '200-1000元';
    return '1000元以上';
  }

  /// Builds the strict 5-key whitelist payload for outbound model inference.
  static AiSanitizedTransactionPayload sanitizeTransaction({
    required String direction,
    required int amountCents,
    String? rawCounterparty,
    String? fallbackName,
    String? productDesc,
    required List<LocalCategory> availableCategories,
    required bool sendExactAmount,
  }) {
    final normalizedDirection = direction == 'income' ? 'income' : 'expense';
    final rawSafeMerchant = sanitizeNormalizedMerchant(
          rawCounterparty,
          fallbackName: fallbackName,
        ) ??
        '';
    final safeMerchant = truncateSafe(rawSafeMerchant, maxMerchantLength);

    var safeSummary = scrubText(productDesc);
    if (safeSummary.isEmpty && fallbackName != null) {
      final scrubbedName = scrubText(fallbackName);
      if (scrubbedName != rawSafeMerchant && scrubbedName != safeMerchant) {
        safeSummary = scrubbedName;
      }
    }
    safeSummary = truncateSafe(safeSummary, maxSummaryLength);

    final filteredCategories = availableCategories
        .where((c) => !c.isArchived && c.direction == normalizedDirection)
        .map(
          (c) => AiCategoryChoice(
            id: c.id,
            name: scrubText(c.name),
          ),
        )
        .where((c) => c.name.isNotEmpty)
        .toList(growable: false);

    return AiSanitizedTransactionPayload(
      merchant: safeMerchant,
      summary: safeSummary,
      direction: normalizedDirection,
      amountHint: formatAmountHint(
        amountCents: amountCents,
        sendExactAmount: sendExactAmount,
      ),
      categories: filteredCategories,
    );
  }

  static AiSanitizedTransactionPayload sanitizeOfflineTransaction(
    OfflineTransaction tx, {
    required List<LocalCategory> availableCategories,
    required bool sendExactAmount,
  }) {
    final cents = tx.amountCents ??
        WechatAmountUtils.parseLegacyBackfillCents(
          tx.amountDecimal ?? tx.amount,
        ) ??
        0;
    return sanitizeTransaction(
      direction: tx.nature,
      amountCents: cents,
      rawCounterparty: tx.merchantName,
      fallbackName: tx.name,
      productDesc: tx.productDesc,
      availableCategories: availableCategories,
      sendExactAmount: sendExactAmount,
    );
  }

  /// Builds a real sanitized preview JSON map for the Settings screen so users
  /// can inspect the exact data shape sent to the model.
  static Map<String, dynamic> buildPreviewPayload({
    required AiAssistConfig config,
    String? rawMerchant,
    String? rawProductDesc,
    String direction = 'expense',
    int amountCents = 3850,
    List<LocalCategory>? availableCategories,
  }) {
    final cats = availableCategories ?? LocalCategory.builtinDefaults();
    final payload = sanitizeTransaction(
      direction: direction,
      amountCents: amountCents,
      rawCounterparty: rawMerchant ?? '星巴克(中关村店) 13812345678',
      fallbackName: '星巴克',
      productDesc: rawProductDesc ??
          '美式咖啡 余额¥1,850.00 卡号6222021001009988 单号4200002498202611200000000001 user@example.com',
      availableCategories: cats,
      sendExactAmount: config.sendExactAmount,
    );
    return payload.toJson();
  }

  static String truncateSafe(String text, int maxCodeUnits) {
    if (text.length <= maxCodeUnits) return text;
    var end = maxCodeUnits;
    if (end > 0) {
      final lastUnit = text.codeUnitAt(end - 1);
      if (lastUnit >= 0xD800 && lastUnit <= 0xDBFF) {
        end -= 1;
      }
    }
    return text.substring(0, end).trimRight();
  }
}
