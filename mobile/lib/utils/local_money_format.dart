import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/cash_flow.dart';
import 'wechat_amount_utils.dart';

/// Chinese-facing formatting helpers shared by the module 1 local-only screens.
///
/// Amounts are stored as non-negative integer cents; the sign shown in the UI
/// comes from the transaction nature (expense/income), never from the stored
/// value, so a masked or refund-offset figure can never flip direction.
class LocalMoneyFormat {
  LocalMoneyFormat._();

  /// `¥1,234.56` — unsigned magnitude.
  static String plain(int cents) =>
      WechatAmountUtils.formatCentsCurrency(cents.abs());

  /// `-¥38.50` for expenses, `+¥12,500.00` for income, and a bare `¥0.00` for
  /// zero so a floored net expense never renders as `-¥0.00`.
  static String signed(int cents, {required bool expense}) {
    final magnitude = WechatAmountUtils.formatCentsCurrency(cents.abs());
    if (cents == 0) return magnitude;
    return expense ? '-$magnitude' : '+$magnitude';
  }

  /// `-¥38.50` / `+¥12,500.00` from the stored `nature` column.
  static String byNature(int cents, String nature) =>
      signed(cents, expense: nature != 'income');

  /// Unsigned magnitude for rows excluded from income and spending (internal
  /// transfers, zero-amount rows): a `-` there would imply it was spent.
  static String neutral(int cents) => plain(cents);

  /// `42.5%`.
  static String percent(BuildContext context, double percentPoints) {
    final locale = Localizations.localeOf(context).toString();
    return NumberFormat.decimalPercentPattern(locale: locale, decimalDigits: 1)
        .format(percentPoints / 100);
  }

  /// `2026年11月26日`.
  static String fullDate(BuildContext context, DateTime date) {
    final locale = Localizations.localeOf(context).toString();
    return DateFormat.yMMMMd(locale).format(date);
  }

  /// `11-26 08:42` in the current year, `2025-12-31 20:05` across years.
  static String shortDateTime(BuildContext context, String? iso) {
    final parsed = _parse(iso);
    if (parsed == null) return '';
    final now = DateTime.now();
    final time = '${_two(parsed.hour)}:${_two(parsed.minute)}';
    if (parsed.year == now.year) {
      return '${_two(parsed.month)}-${_two(parsed.day)} $time';
    }
    return '${parsed.year}-${_two(parsed.month)}-${_two(parsed.day)} $time';
  }

  /// `2026年11月26日 08:42:19`.
  static String fullDateTime(BuildContext context, String? iso) {
    final parsed = _parse(iso);
    if (parsed == null) return '';
    return '${parsed.year}年${parsed.month}月${parsed.day}日 '
        '${_two(parsed.hour)}:${_two(parsed.minute)}:${_two(parsed.second)}';
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  /// `2026年11月` for a month label.
  static String monthLabel(BuildContext context, DateTime month) =>
      '${month.year}年${month.month}月';

  /// `2026年11月1日 - 11月26日` (same year collapses the second year).
  static String rangeLabel(BuildContext context, CashFlowDateRange range) {
    if (range.start.year == range.end.year) {
      return '${range.start.year}年${range.start.month}月${range.start.day}日 - '
          '${range.end.month}月${range.end.day}日';
    }
    return '${fullDate(context, range.start)} - ${fullDate(context, range.end)}';
  }

  static DateTime? _parse(String? iso) {
    if (iso == null || iso.isEmpty) return null;
    return DateTime.tryParse(iso)?.toLocal();
  }
}

/// Inclusive month range, clamped to today for the current month so the header
/// never claims data for days that have not happened yet.
CashFlowDateRange monthRange(DateTime month, {DateTime? today}) {
  final now = today ?? DateTime.now();
  final start = DateTime(month.year, month.month, 1);
  final lastDay = DateTime(month.year, month.month + 1, 0);
  final end = (start.year == now.year && start.month == now.month)
      ? DateTime(now.year, now.month, now.day)
      : lastDay;
  return CashFlowDateRange(start, end);
}
