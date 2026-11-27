import 'dart:typed_data';

class AutoCaptureConfig {
  final bool enabled;
  final bool captureWechat;
  final bool captureBank;

  const AutoCaptureConfig({
    this.enabled = false,
    this.captureWechat = true,
    this.captureBank = true,
  });

  AutoCaptureConfig copyWith({
    bool? enabled,
    bool? captureWechat,
    bool? captureBank,
  }) {
    return AutoCaptureConfig(
      enabled: enabled ?? this.enabled,
      captureWechat: captureWechat ?? this.captureWechat,
      captureBank: captureBank ?? this.captureBank,
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'captureWechat': captureWechat,
        'captureBank': captureBank,
      };

  factory AutoCaptureConfig.fromMap(Map<Object?, Object?>? map) {
    if (map == null) return const AutoCaptureConfig();
    return AutoCaptureConfig(
      enabled: map['enabled'] == true,
      captureWechat: map['captureWechat'] != false,
      captureBank: map['captureBank'] != false,
    );
  }
}

class CapturedNotificationRaw {
  final String id;
  final String packageName;
  final String appLabel;
  final String title;
  final String text;
  final int postTimeMs;

  const CapturedNotificationRaw({
    required this.id,
    required this.packageName,
    required this.appLabel,
    required this.title,
    required this.text,
    required this.postTimeMs,
  });

  DateTime get occurredAt => postTimeMs > 0
      ? DateTime.fromMillisecondsSinceEpoch(postTimeMs)
      : DateTime.now();

  factory CapturedNotificationRaw.fromMap(Map<Object?, Object?> map) {
    return CapturedNotificationRaw(
      id: (map['id'] ?? '').toString(),
      packageName: (map['packageName'] ?? '').toString(),
      appLabel: (map['appLabel'] ?? '').toString(),
      title: (map['title'] ?? '').toString(),
      text: (map['text'] ?? '').toString(),
      postTimeMs: (map['postTimeMs'] as num?)?.toInt() ?? 0,
    );
  }
}

class ParsedNotificationTransaction {
  /// `'wechat_notify'` or `'bank_notify'`.
  final String source;
  final String accountId;
  final String accountName;
  final DateTime occurredAt;
  final String occurredAtIso;
  final String date;
  final int amountCents;
  final String nature; // 'expense' or 'income'
  final bool isRefund;
  final bool isInternalTransfer;
  final String displayName;
  final String? counterparty;
  final String? normalizedMerchant;
  final String? paymentMethod;
  final String? rawType;
  final String rawSummary;
  final String externalId;

  const ParsedNotificationTransaction({
    required this.source,
    required this.accountId,
    required this.accountName,
    required this.occurredAt,
    required this.occurredAtIso,
    required this.date,
    required this.amountCents,
    required this.nature,
    required this.isRefund,
    required this.isInternalTransfer,
    required this.displayName,
    this.counterparty,
    this.normalizedMerchant,
    this.paymentMethod,
    this.rawType,
    required this.rawSummary,
    required this.externalId,
  });
}

class NotificationIngestResult {
  final int totalReceived;
  final int insertedCount;
  final int skippedDuplicateCount;
  final int skippedOfficialAlignedCount;
  final int ignoredNonTransactionCount;

  const NotificationIngestResult({
    required this.totalReceived,
    required this.insertedCount,
    required this.skippedDuplicateCount,
    required this.skippedOfficialAlignedCount,
    required this.ignoredNonTransactionCount,
  });

  static const empty = NotificationIngestResult(
    totalReceived: 0,
    insertedCount: 0,
    skippedDuplicateCount: 0,
    skippedOfficialAlignedCount: 0,
    ignoredNonTransactionCount: 0,
  );
}

class SharedBillPayload {
  final String name;
  final Uint8List bytes;

  const SharedBillPayload({
    required this.name,
    required this.bytes,
  });
}
