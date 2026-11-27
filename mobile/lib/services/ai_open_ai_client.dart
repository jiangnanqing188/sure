import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/ai_assist_models.dart';
import 'ai_payload_sanitizer.dart';
import 'log_service.dart';

/// Lightweight OpenAI-compatible HTTP client supporting dependency-injected
/// `http.Client`, strict URL scheme/LAN validation, Markdown JSON-fence
/// stripping, and secret-free Chinese error classification.
class AiOpenAiClient {
  AiOpenAiClient({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;
  final LogService _log = LogService.instance;

  static final RegExp _bearerPattern =
      RegExp(r'\bBearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false);
  static final RegExp _skKeyPattern = RegExp(r'\bsk-[A-Za-z0-9_-]{6,}\b');
  static final RegExp _googleKeyPattern = RegExp(r'\bAIza[A-Za-z0-9_-]{10,}\b');
  static final RegExp _fencePattern = RegExp(
    r'```(?:json)?\s*([\s\S]*?)\s*```',
    caseSensitive: false,
  );

  /// Validates that [rawUrl] uses `https://`, or an explicit LAN/loopback
  /// `http://` endpoint (`localhost`, `127.0.0.1`, `10.*`, `192.168.*`) for
  /// self-hosted Ollama/vLLM instances.
  static Uri validateBaseUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidBaseUrl,
        'API 地址不能为空',
      );
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const AiAssistException(
        AiErrorCode.invalidBaseUrl,
        'API 地址格式不合法，请检查后重试',
      );
    }

    final scheme = uri.scheme.toLowerCase();
    final host = uri.host.toLowerCase();

    if (scheme == 'https') {
      return uri;
    }

    if (scheme == 'http' && _isAllowedLanOrLoopbackHost(host)) {
      return uri;
    }

    throw const AiAssistException(
      AiErrorCode.invalidBaseUrl,
      '仅支持 HTTPS 地址，或局域网自建 HTTP 服务（localhost / 127.0.0.1 / 10.* / 192.168.*）',
    );
  }

  static Uri buildChatCompletionsUri(String rawBaseUrl) {
    final baseUri = validateBaseUrl(rawBaseUrl);
    var path = baseUri.path;
    while (path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (!path.endsWith('/chat/completions')) {
      path = '$path/chat/completions';
    }
    return baseUri.replace(path: path);
  }

  /// Strips Markdown ```json code fences and surrounding prose, then parses a
  /// JSON object map safely.
  static Map<String, dynamic> parseJsonObjectFromContent(String rawContent) {
    final trimmed = rawContent.trim();
    if (trimmed.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型返回内容为空，无法解析结果',
      );
    }

    // 1. Try direct JSON decode first.
    final direct = _tryDecodeJsonMap(trimmed);
    if (direct != null) return direct;

    // 2. Try any Markdown ```json / ``` fenced blocks.
    for (final match in _fencePattern.allMatches(trimmed)) {
      final inner = match.group(1)?.trim();
      if (inner == null || inner.isEmpty) continue;
      final decoded = _tryDecodeJsonMap(inner);
      if (decoded != null) return decoded;
    }

    // 3. Scan balanced JSON object spans in case prose wraps the JSON.
    for (final candidate in _extractBalancedJsonObjects(trimmed)) {
      final decoded = _tryDecodeJsonMap(candidate);
      if (decoded != null) return decoded;
    }

    throw const AiAssistException(
      AiErrorCode.invalidResponse,
      '模型输出无法解析为有效 JSON',
    );
  }

  /// Scrubs any occurrence of [apiKey] and common key patterns so secrets are
  /// never echoed in exceptions or logs.
  static String scrubSensitiveText(String text, {String? apiKey}) {
    var out = text;
    final trimmedKey = apiKey?.trim();
    if (trimmedKey != null && trimmedKey.isNotEmpty) {
      out = out.replaceAll(trimmedKey, '[REDACTED_KEY]');
    }
    out = out
        .replaceAll(_bearerPattern, 'Bearer [REDACTED]')
        .replaceAll(_skKeyPattern, '[REDACTED_KEY]')
        .replaceAll(_googleKeyPattern, '[REDACTED_KEY]');
    return out;
  }

  /// Verifies endpoint connectivity and API key validity using a minimal chat
  /// completion request. Does not require `config.enabled == true` so users can
  /// test settings before turning the switch on.
  Future<AiConnectionTestResult> testConnection(
    AiAssistConfig config,
    String apiKey,
  ) async {
    final trimmedKey = apiKey.trim();
    if (trimmedKey.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.missingApiKey,
        '尚未配置 API Key，请先填写密钥',
      );
    }
    final uri = buildChatCompletionsUri(config.effectiveBaseUrl);
    final model = config.effectiveTextModel;
    if (model.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidModel,
        '尚未配置文本模型名称',
      );
    }

    final sw = Stopwatch()..start();
    final content = await _postChatCompletion(
      uri: uri,
      apiKey: trimmedKey,
      timeout: config.timeoutDuration,
      body: {
        'model': model,
        'temperature': 0,
        'max_tokens': 24,
        'messages': const [
          {
            'role': 'user',
            'content': 'Reply with {"ok": true} only.',
          },
        ],
      },
    );
    sw.stop();

    if (content.trim().isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型服务返回空响应',
      );
    }

    return AiConnectionTestResult(
      ok: true,
      model: model,
      latencyMs: sw.elapsedMilliseconds,
      message: '连接成功（模型：$model，耗时 ${sw.elapsedMilliseconds} ms）',
    );
  }

  Future<Map<String, dynamic>> chatCompletionJson({
    required AiAssistConfig config,
    required String apiKey,
    required String systemPrompt,
    required String userPrompt,
    double temperature = 0.1,
  }) async {
    _assertEnabledAndConfigured(config, apiKey);
    final model = config.effectiveTextModel;
    if (model.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidModel,
        '尚未配置文本模型名称',
      );
    }
    final uri = buildChatCompletionsUri(config.effectiveBaseUrl);
    final content = await _postChatCompletion(
      uri: uri,
      apiKey: apiKey.trim(),
      timeout: config.timeoutDuration,
      body: {
        'model': model,
        'temperature': temperature,
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {'role': 'user', 'content': userPrompt},
        ],
      },
    );
    return parseJsonObjectFromContent(content);
  }

  Future<Map<String, dynamic>> visionCompletionJson({
    required AiAssistConfig config,
    required String apiKey,
    required String systemPrompt,
    required String userPrompt,
    required String imageDataUri,
    double temperature = 0.1,
  }) async {
    _assertEnabledAndConfigured(config, apiKey);
    final model = config.effectiveVisionModel;
    if (model.isEmpty) {
      throw const AiAssistException(
        AiErrorCode.invalidModel,
        '尚未配置多模态视觉模型或默认模型名称',
      );
    }
    final uri = buildChatCompletionsUri(config.effectiveBaseUrl);
    final content = await _postChatCompletion(
      uri: uri,
      apiKey: apiKey.trim(),
      timeout: config.timeoutDuration,
      body: {
        'model': model,
        'temperature': temperature,
        'messages': [
          {'role': 'system', 'content': systemPrompt},
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': userPrompt},
              {
                'type': 'image_url',
                'image_url': {'url': imageDataUri},
              },
            ],
          },
        ],
      },
    );
    return parseJsonObjectFromContent(content);
  }

  void _assertEnabledAndConfigured(AiAssistConfig config, String apiKey) {
    if (!config.enabled) {
      throw const AiAssistException(
        AiErrorCode.disabled,
        'AI 辅助功能未启用，未发起任何网络请求',
      );
    }
    if (apiKey.trim().isEmpty) {
      throw const AiAssistException(
        AiErrorCode.missingApiKey,
        '尚未配置 API Key，请先在设置中填写',
      );
    }
  }

  Future<String> _postChatCompletion({
    required Uri uri,
    required String apiKey,
    required Duration timeout,
    required Map<String, dynamic> body,
  }) async {
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..maxRedirects = 0
        ..headers.addAll({
          'Content-Type': 'application/json; charset=utf-8',
          'Accept': 'application/json',
          'Authorization': 'Bearer $apiKey',
        })
        ..body = jsonEncode(body);
      final response = await () async {
        final streamed = await _httpClient.send(request);
        return await http.Response.fromStream(streamed);
      }().timeout(timeout);

      if (response.statusCode >= 300 && response.statusCode < 400) {
        throw AiAssistException(
          AiErrorCode.invalidBaseUrl,
          '模型服务返回了重定向（HTTP ${response.statusCode}），已拒绝自动跳转以防密钥或数据泄漏，请填写最终地址',
          statusCode: response.statusCode,
        );
      }

      final rawBody = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw AiAssistException(
          AiErrorCode.unauthorized,
          'API Key 鉴权失败（HTTP ${response.statusCode}），请检查密钥是否有效',
          statusCode: response.statusCode,
        );
      }
      if (response.statusCode == 429) {
        throw const AiAssistException(
          AiErrorCode.rateLimited,
          '请求过于频繁或账户额度不足（HTTP 429），请稍后再试',
          statusCode: 429,
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final safeReason = _extractSafeServerError(rawBody, apiKey: apiKey);
        throw AiAssistException(
          AiErrorCode.serverError,
          safeReason == null
              ? '模型服务返回异常（HTTP ${response.statusCode}）'
              : '模型服务返回异常（HTTP ${response.statusCode}）：$safeReason',
          statusCode: response.statusCode,
        );
      }

      final decoded = jsonDecode(rawBody);
      if (decoded is! Map) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型服务返回结构异常（非 JSON 对象）',
        );
      }
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型服务未返回候选结果（choices 为空）',
        );
      }
      final firstChoice = choices.first;
      if (firstChoice is! Map) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型服务返回候选条目格式错误',
        );
      }
      final message = firstChoice['message'];
      if (message is! Map) {
        throw const AiAssistException(
          AiErrorCode.invalidResponse,
          '模型响应缺少 message 字段',
        );
      }
      return _extractMessageText(message['content']);
    } on AiAssistException catch (e) {
      _log.warning('AiOpenAiClient', 'AI request error: ${e.code.name}');
      rethrow;
    } on TimeoutException {
      _log.warning('AiOpenAiClient', 'AI request timed out');
      throw const AiAssistException(
        AiErrorCode.timeout,
        '模型请求超时，请检查网络连接或适当调大超时时间',
      );
    } on SocketException catch (e) {
      _log.warning('AiOpenAiClient', 'AI socket failure: ${e.runtimeType}');
      throw const AiAssistException(
        AiErrorCode.networkError,
        '网络连接失败，无法连接到模型服务',
      );
    } on http.ClientException catch (e) {
      final safeMsg = scrubSensitiveText(e.message, apiKey: apiKey);
      _log.warning('AiOpenAiClient', 'AI HTTP client error: ${e.runtimeType}');
      throw AiAssistException(
        AiErrorCode.networkError,
        safeMsg.isEmpty ? '网络请求失败，请检查模型服务地址' : '网络请求失败：$safeMsg',
      );
    } on FormatException {
      _log.warning('AiOpenAiClient', 'AI response JSON decode failed');
      throw const AiAssistException(
        AiErrorCode.invalidResponse,
        '模型服务返回了非合法 JSON 响应',
      );
    } catch (e) {
      _log.warning('AiOpenAiClient', 'AI unexpected error: ${e.runtimeType}');
      throw const AiAssistException(
        AiErrorCode.networkError,
        '调用模型服务失败，请稍后重试',
      );
    }
  }

  static String _extractMessageText(Object? content) {
    if (content is String) return content;
    if (content is List) {
      final buffer = StringBuffer();
      for (final part in content) {
        if (part is Map && part['text'] is String) {
          buffer.writeln(part['text'] as String);
        } else if (part is String) {
          buffer.writeln(part);
        }
      }
      return buffer.toString().trim();
    }
    return '';
  }

  static String? _extractSafeServerError(String rawBody, {String? apiKey}) {
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map) {
        final err = decoded['error'];
        String? msg;
        if (err is Map && err['message'] is String) {
          msg = err['message'] as String;
        } else if (decoded['message'] is String) {
          msg = decoded['message'] as String;
        }
        if (msg != null && msg.trim().isNotEmpty) {
          final scrubbed = scrubSensitiveText(msg.trim(), apiKey: apiKey);
          return scrubbed.length > 120
              ? '${AiPayloadSanitizer.truncateSafe(scrubbed, 120)}…'
              : scrubbed;
        }
      }
    } catch (_) {
      // Ignore unparseable server error body.
    }
    return null;
  }

  static Map<String, dynamic>? _tryDecodeJsonMap(String candidate) {
    try {
      final decoded = jsonDecode(candidate);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static List<String> _extractBalancedJsonObjects(String text) {
    final results = <String>[];
    var depth = 0;
    var start = -1;
    var inString = false;
    var escaped = false;

    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (inString) {
        if (escaped) {
          escaped = false;
        } else if (ch == r'\') {
          escaped = true;
        } else if (ch == '"') {
          inString = false;
        }
        continue;
      }

      if (ch == '"') {
        inString = true;
        continue;
      }
      if (ch == '{') {
        if (depth == 0) start = i;
        depth++;
      } else if (ch == '}') {
        if (depth > 0) {
          depth--;
          if (depth == 0 && start >= 0) {
            results.add(text.substring(start, i + 1));
            start = -1;
          }
        }
      }
    }
    return results;
  }

  static final RegExp _strictOctetPattern = RegExp(r'^(0|[1-9]\d*)$');

  static bool _isAllowedLanOrLoopbackHost(String host) {
    if (host == 'localhost' || host == '127.0.0.1') {
      return true;
    }
    final parts = host.split('.');
    if (parts.length != 4) return false;
    final octets = <int>[];
    for (final p in parts) {
      if (!_strictOctetPattern.hasMatch(p)) return false;
      final v = int.tryParse(p);
      if (v == null || v < 0 || v > 255) return false;
      octets.add(v);
    }
    if (octets[0] == 10) return true;
    if (octets[0] == 192 && octets[1] == 168) return true;
    return false;
  }
}
