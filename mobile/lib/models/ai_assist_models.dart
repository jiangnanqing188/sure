import 'offline_transaction.dart';

/// Built-in OpenAI-compatible provider presets for Phase 4B opt-in AI assist.
enum AiProviderPreset {
  deepseek(
    id: 'deepseek',
    label: 'DeepSeek',
    defaultBaseUrl: 'https://api.deepseek.com/v1',
    defaultTextModel: 'deepseek-chat',
    defaultVisionModel: '',
  ),
  dashscope(
    id: 'dashscope',
    label: '通义千问 (DashScope)',
    defaultBaseUrl: 'https://dashscope.aliyuncs.com/compatible-mode/v1',
    defaultTextModel: 'qwen-plus',
    defaultVisionModel: 'qwen-vl-plus',
  ),
  zhipu(
    id: 'zhipu',
    label: '智谱 GLM',
    defaultBaseUrl: 'https://open.bigmodel.cn/api/paas/v4',
    defaultTextModel: 'glm-4-flash',
    defaultVisionModel: 'glm-4v-flash',
  ),
  openai(
    id: 'openai',
    label: 'OpenAI',
    defaultBaseUrl: 'https://api.openai.com/v1',
    defaultTextModel: 'gpt-4o-mini',
    defaultVisionModel: 'gpt-4o-mini',
  ),
  openrouter(
    id: 'openrouter',
    label: 'OpenRouter',
    defaultBaseUrl: 'https://openrouter.ai/api/v1',
    defaultTextModel: 'openai/gpt-4o-mini',
    defaultVisionModel: 'openai/gpt-4o-mini',
  ),
  custom(
    id: 'custom',
    label: '自定义 (OpenAI 兼容)',
    defaultBaseUrl: '',
    defaultTextModel: '',
    defaultVisionModel: '',
  );

  const AiProviderPreset({
    required this.id,
    required this.label,
    required this.defaultBaseUrl,
    required this.defaultTextModel,
    required this.defaultVisionModel,
  });

  final String id;
  final String label;
  final String defaultBaseUrl;
  final String defaultTextModel;
  final String defaultVisionModel;

  static AiProviderPreset fromId(String? id) {
    final normalized = id?.trim().toLowerCase();
    for (final value in AiProviderPreset.values) {
      if (value.id == normalized) return value;
    }
    return AiProviderPreset.deepseek;
  }
}

/// Non-sensitive configuration for optional AI classification and receipt OCR.
///
/// API keys are stored exclusively in `flutter_secure_storage` and never
/// appear on this model.
class AiAssistConfig {
  static const int defaultTimeoutSeconds = 25;
  static const int minTimeoutSeconds = 5;
  static const int maxTimeoutSeconds = 120;

  final bool enabled;
  final AiProviderPreset preset;
  final String baseUrl;
  final String textModel;
  final String visionModel;
  final bool sendExactAmount;
  final int timeoutSeconds;

  const AiAssistConfig({
    this.enabled = false,
    this.preset = AiProviderPreset.deepseek,
    this.baseUrl = 'https://api.deepseek.com/v1',
    this.textModel = 'deepseek-chat',
    this.visionModel = '',
    this.sendExactAmount = false,
    this.timeoutSeconds = defaultTimeoutSeconds,
  });

  factory AiAssistConfig.forPreset(
    AiProviderPreset preset, {
    bool enabled = false,
    bool sendExactAmount = false,
    int timeoutSeconds = defaultTimeoutSeconds,
  }) {
    return AiAssistConfig(
      enabled: enabled,
      preset: preset,
      baseUrl: preset.defaultBaseUrl,
      textModel: preset.defaultTextModel,
      visionModel: preset.defaultVisionModel,
      sendExactAmount: sendExactAmount,
      timeoutSeconds: _clampTimeout(timeoutSeconds),
    );
  }

  String get effectiveBaseUrl {
    final trimmed = baseUrl.trim();
    return trimmed.isNotEmpty ? trimmed : preset.defaultBaseUrl;
  }

  String get effectiveTextModel {
    final trimmed = textModel.trim();
    return trimmed.isNotEmpty ? trimmed : preset.defaultTextModel;
  }

  /// Uses configured [visionModel] if non-empty, otherwise falls back to
  /// [effectiveTextModel] (for multimodal-capable unified models).
  String get effectiveVisionModel {
    final trimmed = visionModel.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return effectiveTextModel;
  }

  Duration get timeoutDuration =>
      Duration(seconds: _clampTimeout(timeoutSeconds));

  AiAssistConfig copyWith({
    bool? enabled,
    AiProviderPreset? preset,
    String? baseUrl,
    String? textModel,
    String? visionModel,
    bool? sendExactAmount,
    int? timeoutSeconds,
  }) {
    return AiAssistConfig(
      enabled: enabled ?? this.enabled,
      preset: preset ?? this.preset,
      baseUrl: baseUrl ?? this.baseUrl,
      textModel: textModel ?? this.textModel,
      visionModel: visionModel ?? this.visionModel,
      sendExactAmount: sendExactAmount ?? this.sendExactAmount,
      timeoutSeconds: _clampTimeout(timeoutSeconds ?? this.timeoutSeconds),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'enabled': enabled,
      'preset': preset.id,
      'base_url': baseUrl,
      'text_model': textModel,
      'vision_model': visionModel,
      'send_exact_amount': sendExactAmount,
      'timeout_seconds': _clampTimeout(timeoutSeconds),
    };
  }

  factory AiAssistConfig.fromJson(Map<String, dynamic> json) {
    final preset = AiProviderPreset.fromId(json['preset'] as String?);
    final rawTimeout = (json['timeout_seconds'] as num?)?.toInt();
    return AiAssistConfig(
      enabled: json['enabled'] == true,
      preset: preset,
      baseUrl: (json['base_url'] as String?) ?? preset.defaultBaseUrl,
      textModel: (json['text_model'] as String?) ?? preset.defaultTextModel,
      visionModel:
          (json['vision_model'] as String?) ?? preset.defaultVisionModel,
      sendExactAmount: json['send_exact_amount'] == true,
      timeoutSeconds: _clampTimeout(rawTimeout ?? defaultTimeoutSeconds),
    );
  }

  static int _clampTimeout(int value) {
    if (value <= 0) return defaultTimeoutSeconds;
    if (value < minTimeoutSeconds) return minTimeoutSeconds;
    if (value > maxTimeoutSeconds) return maxTimeoutSeconds;
    return value;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is AiAssistConfig &&
            other.enabled == enabled &&
            other.preset == preset &&
            other.baseUrl == baseUrl &&
            other.textModel == textModel &&
            other.visionModel == visionModel &&
            other.sendExactAmount == sendExactAmount &&
            other.timeoutSeconds == timeoutSeconds);
  }

  @override
  int get hashCode => Object.hash(
        enabled,
        preset,
        baseUrl,
        textModel,
        visionModel,
        sendExactAmount,
        timeoutSeconds,
      );
}

enum AiErrorCode {
  disabled,
  missingApiKey,
  invalidBaseUrl,
  invalidModel,
  unauthorized,
  rateLimited,
  timeout,
  networkError,
  serverError,
  invalidResponse,
  invalidImage,
  duplicateDetected,
}

class AiAssistException implements Exception {
  final AiErrorCode code;
  final String message;
  final int? statusCode;

  const AiAssistException(
    this.code,
    this.message, {
    this.statusCode,
  });

  @override
  String toString() =>
      'AiAssistException($code${statusCode != null ? ', status=$statusCode' : ''}): $message';
}

class AiConnectionTestResult {
  final bool ok;
  final String model;
  final int latencyMs;
  final String message;

  const AiConnectionTestResult({
    required this.ok,
    required this.model,
    required this.latencyMs,
    required this.message,
  });
}

class AiCategoryChoice {
  final String id;
  final String name;

  const AiCategoryChoice({
    required this.id,
    required this.name,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
      };
}

class AiSanitizedTransactionPayload {
  final String merchant;
  final String summary;
  final String direction;
  final String amountHint;
  final List<AiCategoryChoice> categories;

  const AiSanitizedTransactionPayload({
    required this.merchant,
    required this.summary,
    required this.direction,
    required this.amountHint,
    required this.categories,
  });

  Map<String, dynamic> toJson() => {
        'merchant': merchant,
        'summary': summary,
        'direction': direction,
        'amount_hint': amountHint,
        'categories': categories.map((c) => c.toJson()).toList(growable: false),
      };
}

class AiCategorySuggestion {
  final String transactionId;
  final String? normalizedMerchant;
  final String suggestedCategoryId;
  final String suggestedCategoryName;
  final double confidence;
  final String reason;
  final AiSanitizedTransactionPayload sanitizedInput;
  final bool fromBatchDedup;

  const AiCategorySuggestion({
    required this.transactionId,
    this.normalizedMerchant,
    required this.suggestedCategoryId,
    required this.suggestedCategoryName,
    required this.confidence,
    required this.reason,
    required this.sanitizedInput,
    this.fromBatchDedup = false,
  });
}

class AiBatchSuggestionResult {
  final List<AiCategorySuggestion> suggestions;
  final Map<String, AiAssistException> errorsByTransactionId;
  final int apiCallCount;
  final int totalRequested;

  const AiBatchSuggestionResult({
    required this.suggestions,
    required this.errorsByTransactionId,
    required this.apiCallCount,
    required this.totalRequested,
  });

  static const AiBatchSuggestionResult empty = AiBatchSuggestionResult(
    suggestions: [],
    errorsByTransactionId: {},
    apiCallCount: 0,
    totalRequested: 0,
  );

  int get deduplicatedSavedCalls =>
      totalRequested > apiCallCount ? totalRequested - apiCallCount : 0;
}

enum AiReceiptImageFormat {
  png,
  jpeg,
  webp,
}

class AiReceiptValidationResult {
  final bool valid;
  final AiReceiptImageFormat? format;
  final String? mimeType;
  final int byteLength;
  final String? errorMessage;

  const AiReceiptValidationResult({
    required this.valid,
    this.format,
    this.mimeType,
    required this.byteLength,
    this.errorMessage,
  });
}

class AiReceiptDraft {
  final DateTime occurredAt;
  final String direction;
  final int amountCents;
  final String merchantName;
  final String productDesc;
  final String suggestedCategoryId;
  final String suggestedCategoryName;
  final double confidence;
  final String reason;
  final String rawSnippet;

  AiReceiptDraft({
    required this.occurredAt,
    required this.direction,
    required this.amountCents,
    required this.merchantName,
    required this.productDesc,
    required this.suggestedCategoryId,
    required this.suggestedCategoryName,
    required this.confidence,
    required this.reason,
    required this.rawSnippet,
  }) {
    if (amountCents < 0) {
      throw ArgumentError.value(
        amountCents,
        'amountCents',
        'Must be non-negative integer cents',
      );
    }
  }

  AiReceiptDraft copyWith({
    DateTime? occurredAt,
    String? direction,
    int? amountCents,
    String? merchantName,
    String? productDesc,
    String? suggestedCategoryId,
    String? suggestedCategoryName,
    double? confidence,
    String? reason,
    String? rawSnippet,
  }) {
    return AiReceiptDraft(
      occurredAt: occurredAt ?? this.occurredAt,
      direction: direction ?? this.direction,
      amountCents: amountCents ?? this.amountCents,
      merchantName: merchantName ?? this.merchantName,
      productDesc: productDesc ?? this.productDesc,
      suggestedCategoryId: suggestedCategoryId ?? this.suggestedCategoryId,
      suggestedCategoryName:
          suggestedCategoryName ?? this.suggestedCategoryName,
      confidence: confidence ?? this.confidence,
      reason: reason ?? this.reason,
      rawSnippet: rawSnippet ?? this.rawSnippet,
    );
  }
}

class AiReceiptDuplicateCandidate {
  final String localId;
  final String name;
  final String date;
  final int amountCents;
  final String? source;

  const AiReceiptDuplicateCandidate({
    required this.localId,
    required this.name,
    required this.date,
    required this.amountCents,
    this.source,
  });
}

class AiReceiptCommitResult {
  final bool committed;
  final bool isDuplicateConflict;
  final OfflineTransaction? transaction;
  final List<AiReceiptDuplicateCandidate> duplicateCandidates;
  final String? externalId;
  final String message;

  const AiReceiptCommitResult({
    required this.committed,
    required this.isDuplicateConflict,
    this.transaction,
    this.duplicateCandidates = const [],
    this.externalId,
    required this.message,
  });
}
