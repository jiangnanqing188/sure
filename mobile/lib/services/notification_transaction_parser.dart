import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../models/auto_capture_models.dart';
import '../utils/wechat_amount_utils.dart';
import 'database_helper.dart';
import 'merchant_normalizer.dart';

/// Pure Dart parser converting Android notifications from WeChat Pay and
/// mainstream Chinese banking apps / bank SMS into deterministic local
/// transactions with integer-cent amounts and dedup fingerprints.
class NotificationTransactionParser {
  NotificationTransactionParser._();

  static const String wechatPackage = 'com.tencent.mm';

  static const Map<String, (String id, String name)> _bankByKeyword = {
    '招商银行': ('local_bank_cmb', '招商银行'),
    '招行': ('local_bank_cmb', '招商银行'),
    '工商银行': ('local_bank_icbc', '工商银行'),
    '工行': ('local_bank_icbc', '工商银行'),
    '建设银行': ('local_bank_ccb', '建设银行'),
    '建行': ('local_bank_ccb', '建设银行'),
    '农业银行': ('local_bank_abc', '农业银行'),
    '农行': ('local_bank_abc', '农业银行'),
    '中国银行': ('local_bank_boc', '中国银行'),
    '中行': ('local_bank_boc', '中国银行'),
    '交通银行': ('local_bank_comm', '交通银行'),
    '交行': ('local_bank_comm', '交通银行'),
    '邮储银行': ('local_bank_psbc', '邮储银行'),
    '邮政储蓄': ('local_bank_psbc', '邮储银行'),
    '中信银行': ('local_bank_citic', '中信银行'),
    '光大银行': ('local_bank_ceb', '光大银行'),
    '平安银行': ('local_bank_pingan', '平安银行'),
    '浦发银行': ('local_bank_spdb', '浦发银行'),
    '兴业银行': ('local_bank_cib', '兴业银行'),
    '民生银行': ('local_bank_cmbc', '民生银行'),
    '广发银行': ('local_bank_cgb', '广发银行'),
  };

  static const Map<String, (String id, String name)> _bankByPackage = {
    'cmb.pb': ('local_bank_cmb', '招商银行'),
    'com.icbc': ('local_bank_icbc', '工商银行'),
    'com.chinamworld.main': ('local_bank_ccb', '建设银行'),
    'com.android.bankabc': ('local_bank_abc', '农业银行'),
    'com.chinamworld.bocmbci': ('local_bank_boc', '中国银行'),
    'com.bankcomm.Bankcomm': ('local_bank_comm', '交通银行'),
    'com.yitong.mbank.psbc': ('local_bank_psbc', '邮储银行'),
    'com.ecitic.bank.mobile': ('local_bank_citic', '中信银行'),
    'com.cebbank.mobile.cemb': ('local_bank_ceb', '光大银行'),
    'com.pingan.paces.ccms': ('local_bank_pingan', '平安银行'),
    'cn.com.spdb.mobilebank.per': ('local_bank_spdb', '浦发银行'),
    'com.cib.cibmb': ('local_bank_cib', '兴业银行'),
    'cn.com.cmbc.newmbank': ('local_bank_cmbc', '民生银行'),
    'com.cgbchina.xpt': ('local_bank_cgb', '广发银行'),
  };

  static const List<String> _ignoreNonTxHints = [
    '验证码',
    '校验码',
    '动态密码',
    '登录提醒',
    '余额不足',
    '营销',
    '优惠券',
    '广告',
    '账单已出',
    '账单日',
    '还款提醒',
    '额度提升',
    '积分',
  ];

  // Amount patterns ordered from most specific to generic.
  static final List<RegExp> _amountRegexes = [
    RegExp(r'(?:人民币|RMB|CNY)\s*[¥￥]?\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*元?',
        caseSensitive: false),
    RegExp(r'[¥￥]\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)'),
    RegExp(
        r'(?:支付|付款|消费|支出|扣款|收款|到账|入账|转入|转出|退款|退回|提现|充值|还款)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*元'),
    RegExp(r'([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*元'),
  ];

  static final RegExp _cardTailRegex = RegExp(r'(?:尾号|末四位|\*)\s*(\d{4})');

  static final List<RegExp> _merchantExtractors = [
    RegExp(r'(?:收款方|商户|消费商户|交易商户|对方户名|对方)\s*[:：]\s*([^\n，,。;；()（）]{2,40})'),
    RegExp(r'向\s*([^\s，,。;；¥￥0-9]{2,30})\s*(?:付款|支付|转账)'),
    RegExp(r'在\s*([^\s，,。;；¥￥0-9]{2,30})\s*(?:消费|支付|付款)'),
    RegExp(r'给\s*([^\s，,。;；¥￥0-9]{2,30})\s*(?:付款|支付|转账)'),
    RegExp(r'(?:财付通|微信支付|支付宝)[-—_·]\s*([^\s，,。;；¥￥0-9]{2,30})'),
  ];

  /// Attempts to parse [raw] into a structured transaction. Returns `null` for
  /// chat messages, OTP/verification codes, ads, or unparseable alerts.
  static ParsedNotificationTransaction? parse(CapturedNotificationRaw raw) {
    final title = raw.title.trim();
    final text = raw.text.trim();
    final combined = '$title $text'.trim();
    if (combined.isEmpty) return null;

    for (final hint in _ignoreNonTxHints) {
      if (combined.contains(hint)) {
        return null;
      }
    }

    final isWechat = raw.packageName == wechatPackage ||
        title.contains('微信支付') ||
        combined.contains('微信支付凭证') ||
        combined.contains('微信支付收款');

    // Guard WeChat chats: only accept official WeChat Pay system alerts.
    if (raw.packageName == wechatPackage) {
      final isOfficialWechatPay = title.contains('微信支付') ||
          title.contains('微信收款助手') ||
          combined.contains('微信支付凭证') ||
          combined.contains('微信支付收款') ||
          combined.contains('微信支付退款') ||
          combined.contains('零钱提现') ||
          combined.contains('零钱充值');
      if (!isOfficialWechatPay) {
        return null;
      }
    }

    final amountCents = _extractAmountCents(combined);
    if (amountCents == null || amountCents <= 0) {
      return null;
    }

    final resolvedDirection = _resolveDirection(combined);
    if (resolvedDirection == null) {
      return null;
    }

    final occurredAt = raw.occurredAt;
    final occurredAtIso = _formatIsoDateTime(occurredAt);
    final dateStr = _formatIsoDate(occurredAt);
    final tailMatch = _cardTailRegex.firstMatch(combined);
    final cardTail = tailMatch?.group(1);

    late final String source;
    late final String accountId;
    late final String accountName;
    String? paymentMethod;

    if (isWechat) {
      source = 'wechat_notify';
      accountId = DatabaseHelper.defaultWechatAccountId;
      accountName = DatabaseHelper.defaultWechatAccountName;
      paymentMethod = cardTail != null ? '银行卡($cardTail)' : '微信支付通知';
    } else {
      source = 'bank_notify';
      final bank = _resolveBank(raw.packageName, combined);
      accountId = cardTail != null ? '${bank.$1}_$cardTail' : bank.$1;
      accountName = cardTail != null ? '${bank.$2}($cardTail)' : bank.$2;
      paymentMethod = accountName;
    }

    final counterparty = _extractCounterparty(combined, fallbackLabel: isWechat ? null : accountName);
    final normalizedMerchant = MerchantNormalizer.normalize(counterparty);
    final displayName = counterparty ??
        (resolvedDirection.isRefund
            ? (isWechat ? '微信支付退款' : '$accountName退款')
            : resolvedDirection.isInternalTransfer
                ? (isWechat ? '微信资金互转' : '$accountName互转')
                : (isWechat ? '微信支付通知' : '$accountName动账'));

    final minuteBucket = occurredAt.millisecondsSinceEpoch ~/ 60000;
    final fingerprintInput =
        '$source|$accountId|$minuteBucket|${resolvedDirection.nature}|$amountCents|${normalizedMerchant ?? ''}|${_normalizeForHash(combined)}';
    final digest = sha256.convert(utf8.encode(fingerprintInput)).toString();
    final externalId = 'notify_${digest.substring(0, 20)}';

    final rawSummary = combined.length > 140
        ? '${combined.substring(0, 137)}...'
        : combined;

    return ParsedNotificationTransaction(
      source: source,
      accountId: accountId,
      accountName: accountName,
      occurredAt: occurredAt,
      occurredAtIso: occurredAtIso,
      date: dateStr,
      amountCents: amountCents,
      nature: resolvedDirection.nature,
      isRefund: resolvedDirection.isRefund,
      isInternalTransfer: resolvedDirection.isInternalTransfer,
      displayName: displayName,
      counterparty: counterparty,
      normalizedMerchant: normalizedMerchant,
      paymentMethod: paymentMethod,
      rawType: isWechat ? '微信通知自动记账' : '银行通知自动记账',
      rawSummary: rawSummary,
      externalId: externalId,
    );
  }

  static int? _extractAmountCents(String text) {
    // Strip "余额xxx元" / "可用余额xxx" so we never capture account balance as tx amount.
    final withoutBalance = text.replaceAll(
      RegExp(
        r'(?:当前|可用|账户|活期|卡内)?余额\s*(?:为|[:：])?\s*(?:人民币|RMB|CNY)?\s*[¥￥]?\s*[0-9][0-9,]*(?:\.[0-9]{1,2})?\s*元?',
        caseSensitive: false,
      ),
      ' ',
    );

    for (final regex in _amountRegexes) {
      final match = regex.firstMatch(withoutBalance);
      if (match != null) {
        final parsed = WechatAmountUtils.parseWechatAmountCents(match.group(1)!);
        if (parsed != null && parsed > 0) {
          return parsed;
        }
      }
    }
    return null;
  }

  static _NotifyDirection? _resolveDirection(String text) {
    if (text.contains('信用卡还款') ||
        text.contains('零钱提现') ||
        text.contains('零钱充值') ||
        text.contains('自动还款')) {
      final isOutflow = text.contains('提现') ||
          text.contains('转出') ||
          text.contains('还款');
      return _NotifyDirection(
        nature: isOutflow ? 'expense' : 'income',
        isRefund: false,
        isInternalTransfer: true,
      );
    }

    if (text.contains('退款') || text.contains('退回') || text.contains('退还')) {
      return const _NotifyDirection(
        nature: 'income',
        isRefund: true,
        isInternalTransfer: false,
      );
    }

    const expenseTokens = [
      '已支付',
      '支付成功',
      '付款',
      '消费',
      '支出',
      '扣款',
      '扣费',
      '转出',
      '快捷支付',
      '网上支付',
      '扫码支付',
      '微信支付凭证',
    ];
    const incomeTokens = [
      '收款到账',
      '微信支付收款',
      '收款',
      '到账',
      '入账',
      '转入',
      '收入',
      '工资',
      '代发',
      '报销',
    ];

    // Check explicit expense before generic income (e.g. "微信支付凭证 已支付¥28.00").
    final hasExpense = expenseTokens.any(text.contains);
    final hasIncome = incomeTokens.any(text.contains);

    if (hasExpense && !hasIncome) {
      return const _NotifyDirection(
        nature: 'expense',
        isRefund: false,
        isInternalTransfer: false,
      );
    }
    if (hasIncome && !hasExpense) {
      return const _NotifyDirection(
        nature: 'income',
        isRefund: false,
        isInternalTransfer: false,
      );
    }
    if (hasExpense && hasIncome) {
      // Disambiguate "收款方: 星巴克 已支付¥38.00" -> expense.
      if (text.contains('收款方') ||
          text.contains('已支付') ||
          text.contains('消费') ||
          text.contains('支出') ||
          text.contains('扣款')) {
        return const _NotifyDirection(
          nature: 'expense',
          isRefund: false,
          isInternalTransfer: false,
        );
      }
      return const _NotifyDirection(
        nature: 'income',
        isRefund: false,
        isInternalTransfer: false,
      );
    }
    return null;
  }

  static (String, String) _resolveBank(String packageName, String combined) {
    final byPkg = _bankByPackage[packageName];
    if (byPkg != null) return byPkg;
    for (final entry in _bankByKeyword.entries) {
      if (combined.contains(entry.key)) {
        return entry.value;
      }
    }
    return ('local_bank_generic', '国内银行卡');
  }

  static String? _extractCounterparty(
    String text, {
    String? fallbackLabel,
  }) {
    for (final regex in _merchantExtractors) {
      final match = regex.firstMatch(text);
      if (match != null) {
        final raw = match.group(1)?.trim();
        if (raw != null && raw.length >= 2 && !_isGenericWord(raw)) {
          return raw;
        }
      }
    }
    if (text.contains('财付通') || text.contains('微信支付')) {
      return '微信支付商户';
    }
    return fallbackLabel;
  }

  static bool _isGenericWord(String s) {
    const generic = {'人民币', '金额', '成功', '完成', '元', '账户', '储蓄卡', '信用卡'};
    return generic.contains(s);
  }

  static String _normalizeForHash(String text) {
    return text.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();
  }

  static String _formatIsoDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}'
        'T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  static String _formatIsoDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}';
  }
}

class _NotifyDirection {
  final String nature;
  final bool isRefund;
  final bool isInternalTransfer;

  const _NotifyDirection({
    required this.nature,
    required this.isRefund,
    required this.isInternalTransfer,
  });
}
