import 'merchant_normalizer.dart';

class CrossChannelExpenseRef {
  final String localId;
  final String externalId;
  final String accountId;
  final String? accountName;
  final DateTime occurredAt;
  final String date;
  final int amountCents;
  final String? paymentMethod;
  final String? counterparty;
  final String? productDesc;
  final String? rawType;
  final String? notes;
  final int userModifiedMask;

  const CrossChannelExpenseRef({
    required this.localId,
    required this.externalId,
    required this.accountId,
    this.accountName,
    required this.occurredAt,
    required this.date,
    required this.amountCents,
    this.paymentMethod,
    this.counterparty,
    this.productDesc,
    this.rawType,
    this.notes,
    this.userModifiedMask = 0,
  });

  bool get hasExactTime =>
      occurredAt.hour != 0 || occurredAt.minute != 0 || occurredAt.second != 0;

  String? get normalizedMerchant =>
      MerchantNormalizer.normalize(counterparty ?? productDesc);

  String get combinedBankText =>
      '${counterparty ?? ''} ${productDesc ?? ''} ${rawType ?? ''} ${notes ?? ''}'
          .toLowerCase();
}

/// Deterministic cross-channel matcher for WeChat-bound bank card expenses.
///
/// Prevents double-counting when a user pays via WeChat Pay backed by a debit
/// or credit card and later imports both WeChat and bank statements.
class CrossChannelReconciler {
  CrossChannelReconciler._();

  static const Duration exactTimeWindow = Duration(minutes: 15);
  static const String defaultReason = '已与微信绑卡消费关联去重（总支出只计一次）';

  static const List<String> _wechatBankSignals = [
    '财付通',
    '微信',
    'wechat',
    'tenpay',
    '网联',
  ];

  static final RegExp _fourDigitsRegex = RegExp(r'(\d{4})');

  /// Finds the best unmatched WeChat card-bound expense for an incoming bank
  /// expense row. Returns `null` if no high-confidence match exists.
  static CrossChannelExpenseRef? matchWechatForBankExpense({
    required CrossChannelExpenseRef bankExpense,
    required List<CrossChannelExpenseRef> wechatCandidates,
    required Set<String> claimedWechatIds,
  }) {
    if (bankExpense.amountCents <= 0) return null;

    CrossChannelExpenseRef? best;
    Duration? bestDelta;

    for (final wechat in wechatCandidates) {
      if (claimedWechatIds.contains(wechat.externalId)) continue;
      if (!_isPairMatch(wechat: wechat, bank: bankExpense)) continue;

      final delta = bankExpense.occurredAt.difference(wechat.occurredAt).abs();
      if (bestDelta == null || delta < bestDelta) {
        best = wechat;
        bestDelta = delta;
      }
    }
    return best;
  }

  /// Reverse direction: finds the best unmatched bank expense for a newly
  /// committed WeChat card-bound expense (Bank imported first, WeChat second).
  static CrossChannelExpenseRef? matchBankForWechatExpense({
    required CrossChannelExpenseRef wechatExpense,
    required List<CrossChannelExpenseRef> bankCandidates,
    required Set<String> claimedBankLocalIds,
  }) {
    if (wechatExpense.amountCents <= 0) return null;
    if (!_isWechatCardBoundPayment(wechatExpense.paymentMethod)) return null;

    CrossChannelExpenseRef? best;
    Duration? bestDelta;

    for (final bank in bankCandidates) {
      if (claimedBankLocalIds.contains(bank.localId)) continue;
      // Never override a bank row whose accounting flags were locked by user.
      if ((bank.userModifiedMask & 0x08) != 0) continue;
      if (!_isPairMatch(wechat: wechatExpense, bank: bank)) continue;

      final delta = bank.occurredAt.difference(wechatExpense.occurredAt).abs();
      if (bestDelta == null || delta < bestDelta) {
        best = bank;
        bestDelta = delta;
      }
    }
    return best;
  }

  static bool _isPairMatch({
    required CrossChannelExpenseRef wechat,
    required CrossChannelExpenseRef bank,
  }) {
    if (wechat.amountCents != bank.amountCents) return false;
    if (!_isWechatCardBoundPayment(wechat.paymentMethod)) return false;

    // 1. Time window check.
    if (bank.hasExactTime && wechat.hasExactTime) {
      final diff = bank.occurredAt.difference(wechat.occurredAt).abs();
      if (diff > exactTimeWindow) return false;
    } else {
      if (bank.date != wechat.date) return false;
    }

    // 2. Bank identity consistency check (if WeChat payment_method names a
    //    specific bank or 4-digit card tail, ensure it does not conflict with
    //    the bank account).
    if (!_paymentMethodCompatibleWithBank(
      wechatPaymentMethod: wechat.paymentMethod,
      bankAccountId: bank.accountId,
      bankAccountName: bank.accountName,
    )) {
      return false;
    }

    // 3. Bank description evidence: mentions Tenpay/WeChat OR shares the same
    //    normalized merchant name as the WeChat transaction.
    final bankText = bank.combinedBankText;
    final hasWechatSignal = _wechatBankSignals.any(bankText.contains);
    if (hasWechatSignal) return true;

    final wMerchant = wechat.normalizedMerchant;
    final bMerchant = bank.normalizedMerchant;
    if (wMerchant != null &&
        bMerchant != null &&
        wMerchant.isNotEmpty &&
        wMerchant == bMerchant) {
      return true;
    }

    return false;
  }

  /// Pure WeChat wallet (`零钱` / `零钱通`) payments never hit a bank card.
  static bool _isWechatCardBoundPayment(String? paymentMethod) {
    if (paymentMethod == null) return false;
    final pm = paymentMethod.trim();
    if (pm.isEmpty || pm == '/' || pm == '--') return false;
    if (pm == '零钱' ||
        pm == '微信零钱' ||
        pm == '零钱通' ||
        pm == '亲属卡' ||
        pm == '分付') {
      return false;
    }
    return true;
  }

  static bool _paymentMethodCompatibleWithBank({
    required String? wechatPaymentMethod,
    required String bankAccountId,
    required String? bankAccountName,
  }) {
    final pm = (wechatPaymentMethod ?? '').trim();
    if (pm.isEmpty) return true;

    // Card tail check if both carry a 4-digit tail.
    final pmTail = _fourDigitsRegex.firstMatch(pm)?.group(1);
    final bankTail = _fourDigitsRegex
        .firstMatch('${bankAccountName ?? ''} $bankAccountId')
        ?.group(1);
    if (pmTail != null && bankTail != null && pmTail != bankTail) {
      return false;
    }

    // Bank name mismatch guard (e.g. WeChat says 工商银行, bank statement is 招商银行).
    const bankShortNames = [
      '招商',
      '工商',
      '建设',
      '农业',
      '中国银行',
      '交通',
      '邮储',
      '中信',
      '光大',
      '平安',
      '浦发',
      '兴业',
      '民生',
      '广发',
    ];
    final bankLabel = bankAccountName ?? '';
    for (final shortName in bankShortNames) {
      if (pm.contains(shortName) &&
          bankLabel.isNotEmpty &&
          !bankLabel.contains('通用') &&
          !bankLabel.contains('国内银行卡') &&
          !bankLabel.contains(shortName)) {
        return false;
      }
    }
    return true;
  }
}
