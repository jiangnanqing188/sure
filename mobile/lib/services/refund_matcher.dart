import '../models/local_category.dart';

class RefundExpenseCandidate {
  /// Reference ID stored in `transactions.refund_ref_id`: `externalId` when
  /// present, falling back to `localId` for manual entries without externalId.
  final String refId;
  final DateTime occurredAt;
  final String createdAtIso;
  final int amountCents;
  final String? normalizedMerchant;
  final String? merchantOrderId;
  final String? rawStatus;
  final String? categoryId;
  final String? categoryName;
  final String? classifySource;

  const RefundExpenseCandidate({
    required this.refId,
    required this.occurredAt,
    required this.createdAtIso,
    required this.amountCents,
    this.normalizedMerchant,
    this.merchantOrderId,
    this.rawStatus,
    this.categoryId,
    this.categoryName,
    this.classifySource,
  });

  bool get hasInheritableExpenseCategory =>
      categoryId != null &&
      categoryId!.isNotEmpty &&
      categoryId != LocalCategory.refundOffsetCategoryId &&
      categoryId != LocalCategory.internalTransferCategoryId;
}

class RefundMatchRequest {
  final DateTime occurredAt;
  final int amountCents;
  final String? normalizedMerchant;
  final String? merchantOrderId;
  final String? productDesc;

  const RefundMatchRequest({
    required this.occurredAt,
    required this.amountCents,
    this.normalizedMerchant,
    this.merchantOrderId,
    this.productDesc,
  });
}

class RefundMatchResult {
  final String refundRefId;
  final String categoryId;
  final String categoryName;
  final String classifySource;

  const RefundMatchResult({
    required this.refundRefId,
    required this.categoryId,
    required this.categoryName,
    required this.classifySource,
  });
}

/// Deterministic refund-to-original-expense matcher.
///
/// Enforces:
/// 1) `candidate.occurredAt <= refund.occurredAt` within 90 days,
/// 2) Closest-in-time ordering (`occurred_at DESC, created_at DESC`),
/// 3) Priority A (`merchant_order_id`) then Priority B (same normalized
///    merchant + exact amount or refund/expired status),
/// 4) Remaining refundable balance guard (`amountCents - alreadyRefunded >= refundAmount`).
class RefundMatcher {
  RefundMatcher._();

  static const Duration maxLookback = Duration(days: 90);

  /// Finds the best matching expense candidate and decrements its available
  /// remaining refundable cents in [remainingRefundableByRefId].
  static RefundMatchResult? matchAndAllocate({
    required RefundMatchRequest refund,
    required List<RefundExpenseCandidate> candidates,
    required Map<String, int> remainingRefundableByRefId,
  }) {
    if (refund.amountCents <= 0 || candidates.isEmpty) {
      return null;
    }

    final sorted = List<RefundExpenseCandidate>.of(candidates)
      ..sort((a, b) {
        final timeCmp = b.occurredAt.compareTo(a.occurredAt);
        if (timeCmp != 0) return timeCmp;
        return b.createdAtIso.compareTo(a.createdAtIso);
      });

    bool withinWindow(RefundExpenseCandidate c) {
      if (c.occurredAt.isAfter(refund.occurredAt)) return false;
      final diff = refund.occurredAt.difference(c.occurredAt);
      return diff <= maxLookback;
    }

    bool hasEnoughRemaining(RefundExpenseCandidate c) {
      final remaining = remainingRefundableByRefId[c.refId] ?? c.amountCents;
      return remaining >= refund.amountCents;
    }

    RefundExpenseCandidate? matched;

    // Priority A: merchant_order_id exact match or WeChat `订单退款-<merchant_order_id>`
    matched = _firstWhereOrNull(sorted, (c) {
      if (!withinWindow(c) || !hasEnoughRemaining(c)) return false;
      final expOrderId = c.merchantOrderId;
      if (expOrderId == null || expOrderId.isEmpty) return false;
      if (refund.merchantOrderId != null &&
          refund.merchantOrderId == expOrderId) {
        return true;
      }
      if (refund.productDesc != null &&
          refund.productDesc!.contains(expOrderId)) {
        return true;
      }
      return false;
    });

    // Priority B: same normalized merchant + matching amount or refund/return status
    matched ??= _firstWhereOrNull(sorted, (c) {
      if (!withinWindow(c) || !hasEnoughRemaining(c)) return false;
      if (refund.normalizedMerchant == null ||
          refund.normalizedMerchant!.isEmpty ||
          c.normalizedMerchant == null ||
          c.normalizedMerchant!.isEmpty) {
        return false;
      }
      if (c.normalizedMerchant != refund.normalizedMerchant) {
        return false;
      }
      if (c.amountCents == refund.amountCents) {
        return true;
      }
      final status = c.rawStatus ?? '';
      return status.contains('退款') ||
          status.contains('退还') ||
          status.contains('过期');
    });

    if (matched == null || !matched.hasInheritableExpenseCategory) {
      return null;
    }

    final currentRemaining =
        remainingRefundableByRefId[matched.refId] ?? matched.amountCents;
    remainingRefundableByRefId[matched.refId] =
        currentRemaining - refund.amountCents;

    return RefundMatchResult(
      refundRefId: matched.refId,
      categoryId: matched.categoryId!,
      categoryName:
          matched.categoryName ?? LocalCategory.otherExpenseCategoryName,
      classifySource: matched.classifySource ?? 'keyword_rule',
    );
  }

  static T? _firstWhereOrNull<T>(List<T> items, bool Function(T) test) {
    for (final item in items) {
      if (test(item)) return item;
    }
    return null;
  }
}
