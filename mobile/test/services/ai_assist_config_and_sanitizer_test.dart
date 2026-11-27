import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sure_mobile/models/ai_assist_models.dart';
import 'package:sure_mobile/models/local_category.dart';
import 'package:sure_mobile/models/offline_transaction.dart';
import 'package:sure_mobile/services/ai_assist_config_service.dart';
import 'package:sure_mobile/services/ai_open_ai_client.dart';
import 'package:sure_mobile/services/ai_payload_sanitizer.dart';
import 'package:sure_mobile/services/preferences_service.dart';

class InMemorySecretStorage implements AiSecretStorage {
  final Map<String, String> store = {};

  @override
  Future<void> delete({required String key}) async {
    store.remove(key);
  }

  @override
  Future<String?> read({required String key}) async => store[key];

  @override
  Future<void> write({required String key, required String? value}) async {
    if (value == null) {
      store.remove(key);
    } else {
      store[key] = value;
    }
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('AiAssistConfigService & Secure Storage', () {
    test('defaults to disabled, coarse amount hint, and 25s timeout', () async {
      final secretStub = InMemorySecretStorage();
      final service = AiAssistConfigService(secretStorage: secretStub);

      final config = await service.loadConfig();
      expect(config.enabled, isFalse);
      expect(config.sendExactAmount, isFalse);
      expect(config.timeoutSeconds, 25);
      expect(config.preset, AiProviderPreset.deepseek);
      expect(await service.hasApiKey(), isFalse);
      expect(await service.getMaskedApiKey(), isNull);
    });

    test('persists config in SharedPreferences without any API key and stores key in stub', () async {
      final secretStub = InMemorySecretStorage();
      final service = AiAssistConfigService(secretStorage: secretStub);

      final saved = AiAssistConfig.forPreset(
        AiProviderPreset.dashscope,
        enabled: true,
        sendExactAmount: true,
        timeoutSeconds: 30,
      );
      await service.saveConfig(saved);
      await service.saveApiKey('  sk-dashscope-secret-9876  ');

      final prefs = await SharedPreferences.getInstance();
      final rawConfigJson =
          prefs.getString(AiAssistConfigService.configPrefsKey)!;
      expect(rawConfigJson, isNot(contains('sk-dashscope-secret-9876')));
      expect(rawConfigJson, isNot(contains('api_key')));

      final reloaded = await service.loadConfig();
      expect(reloaded, saved);
      expect(secretStub.store[AiAssistConfigService.apiKeyStorageKey],
          'sk-dashscope-secret-9876');
      expect(await service.loadApiKey(), 'sk-dashscope-secret-9876');
      expect(await service.getMaskedApiKey(), 'sk-••••9876');

      await service.saveApiKey('   ');
      expect(await service.hasApiKey(), isFalse);
      expect(secretStub.store, isEmpty);
    });

    test('supports default FlutterSecureStorage and safely masks short/long keys', () async {
      final service = AiAssistConfigService();
      await service.saveApiKey('sk-abcdef1234');
      expect(await service.loadApiKey(), 'sk-abcdef1234');
      expect(await service.getMaskedApiKey(), 'sk-••••1234');

      expect(AiAssistConfigService.maskApiKey(''), '');
      expect(AiAssistConfigService.maskApiKey('abc'), '••••');
      expect(AiAssistConfigService.maskApiKey('123456'), '••••56');
      expect(AiAssistConfigService.maskApiKey('123456789'), '••••6789');
      expect(AiAssistConfigService.maskApiKey('sk-proj-xyz9876'), 'sk-••••9876');
    });

    test('falls back cleanly on malformed persisted config JSON and falls back visionModel to textModel', () async {
      SharedPreferences.setMockInitialValues({
        AiAssistConfigService.configPrefsKey: '{corrupt-json',
      });
      PreferencesService.resetForTest();
      final service = AiAssistConfigService(
        secretStorage: InMemorySecretStorage(),
      );
      final config = await service.loadConfig();
      expect(config.enabled, isFalse);
      expect(config.timeoutSeconds, 25);

      final deepseek = AiAssistConfig.forPreset(AiProviderPreset.deepseek);
      expect(deepseek.visionModel, isEmpty);
      expect(deepseek.effectiveVisionModel, 'deepseek-chat');
    });
  });

  group('AiPayloadSanitizer', () {
    test('strips bank cards, ID cards, phones, order IDs, emails, and balance fragments', () {
      const dirty =
          '用户alice.test+pay@example.com 手机13812345678 '
          '联系+86 139-8765-4321 身份证11010119900101123X '
          '银行卡6222 0210 0100 9988 卡号6214830012345678901 '
          '单号4200002498202611200000000001 流水ICBC2026112100000001 '
          '账户余额：¥18,962.00元 可用余额100.50 手工拿铁咖啡';

      final cleaned = AiPayloadSanitizer.scrubText(dirty);

      expect(cleaned, isNot(contains('alice.test')));
      expect(cleaned, isNot(contains('13812345678')));
      expect(cleaned, isNot(contains('139-8765-4321')));
      expect(cleaned, isNot(contains('11010119900101123X')));
      expect(cleaned, isNot(contains('6222')));
      expect(cleaned, isNot(contains('6214830012345678901')));
      expect(cleaned, isNot(contains('4200002498202611200000000001')));
      expect(cleaned, isNot(contains('ICBC2026112100000001')));
      expect(cleaned, isNot(contains('18,962.00')));
      expect(cleaned, isNot(contains('100.50')));
      expect(cleaned, contains('手工拿铁咖啡'));
    });

    test('truncates summary <= 60 chars safely without breaking UTF-16 surrogate pairs', () {
      final longWithEmoji = '${'咖啡外卖订单' * 9}☕️☕️☕️☕️☕️';
      final tx = OfflineTransaction(
        localId: 'local-tx-999',
        accountId: 'local_wechat_wallet',
        name: '星巴克(中关村店) 13812345678',
        merchantName: '微信支付-星巴克(中关村店)',
        productDesc: '$longWithEmoji 余额¥500.00',
        date: '2026-11-20',
        amount: '38.50',
        amountCents: 3850,
        currency: 'CNY',
        nature: 'expense',
        externalId: '4200002498202611200000000001',
        notes: '卡号6222021001009988',
      );

      final categories = [
        ...LocalCategory.builtinDefaults(),
        LocalCategory(
          id: 'cat_exp_archived',
          name: '已归档测试',
          direction: 'expense',
          color: '#000000',
          lucideIcon: 'shapes',
          sortOrder: 999,
          isArchived: true,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      ];

      final payload = AiPayloadSanitizer.sanitizeOfflineTransaction(
        tx,
        availableCategories: categories,
        sendExactAmount: false,
      );
      final json = payload.toJson();

      expect(json.keys,
          unorderedEquals(['merchant', 'summary', 'direction', 'amount_hint', 'categories']));
      expect(json['merchant'], '星巴克');
      expect(json['direction'], 'expense');
      expect(json['amount_hint'], '20-50元');
      expect((json['summary'] as String).length, lessThanOrEqualTo(60));
      // Must remain valid UTF-16 JSON encodable.
      expect(() => jsonEncode(json), returnsNormally);

      final catIds = (json['categories'] as List)
          .map((c) => (c as Map)['id'])
          .toList();
      expect(catIds, contains('cat_exp_dining'));
      expect(catIds, isNot(contains('cat_exp_archived')));
      expect(catIds, isNot(contains('cat_inc_salary')));
      expect(catIds, isNot(contains('cat_spec_transfer')));
    });

    test('buckets amounts cleanly and respects sendExactAmount in buildPreviewPayload', () {
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 1999, sendExactAmount: false),
        '0-20元',
      );
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 2000, sendExactAmount: false),
        '20-50元',
      );
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 19999, sendExactAmount: false),
        '50-200元',
      );
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 99999, sendExactAmount: false),
        '200-1000元',
      );
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 100000, sendExactAmount: false),
        '1000元以上',
      );
      expect(
        AiPayloadSanitizer.formatAmountHint(
            amountCents: 3850, sendExactAmount: true),
        '38.50元',
      );

      final coarse = AiPayloadSanitizer.buildPreviewPayload(
        config: const AiAssistConfig(sendExactAmount: false),
      );
      expect(coarse['amount_hint'], '20-50元');
      expect(jsonEncode(coarse), isNot(contains('13812345678')));
      expect(jsonEncode(coarse), isNot(contains('6222021001009988')));

      final exact = AiPayloadSanitizer.buildPreviewPayload(
        config: const AiAssistConfig(sendExactAmount: true),
      );
      expect(exact['amount_hint'], '38.50元');
    });

    test('strips domestic bank balance formats including 人民币, leading negative sign, and parenthesized units', () {
      const bankDirty =
          '余额人民币18,962.00元 余额为人民币5230.50元 '
          '余额：-¥120.50 账户余额：−¥88.00 '
          '可用余额(元)：18,962.00 余额（人民币）5000.00 '
          '余额(RMB): 1,234.56 手工拿铁咖啡 余额不足请充值';

      final cleaned = AiPayloadSanitizer.scrubText(bankDirty);

      expect(cleaned, isNot(contains('18,962.00')));
      expect(cleaned, isNot(contains('5230.50')));
      expect(cleaned, isNot(contains('120.50')));
      expect(cleaned, isNot(contains('88.00')));
      expect(cleaned, isNot(contains('5000.00')));
      expect(cleaned, isNot(contains('1,234.56')));
      expect(cleaned, contains('手工拿铁咖啡'));
      expect(cleaned, contains('余额不足请充值'));
    });

    test('normalizes full-width digits before scrubbing PII and truncates long merchant safely', () {
      const fullWidthDirty =
          '手机１３８１２３４５６７８ 身份证１１０１０１１９９００１０１１２３Ｘ '
          '卡号６２２２０２１００１００９９８８ 余额人民币１８,９６２.００元 手工美式';
      final cleaned = AiPayloadSanitizer.scrubText(fullWidthDirty);

      expect(cleaned, isNot(contains('13812345678')));
      expect(cleaned, isNot(contains('11010119900101123X')));
      expect(cleaned, isNot(contains('6222021001009988')));
      expect(cleaned, isNot(contains('18,962.00')));
      expect(cleaned, contains('手工美式'));

      final longMerchant = '${'精品手冲咖啡馆' * 8}☕️☕️☕️☕️☕️';
      final payload = AiPayloadSanitizer.sanitizeTransaction(
        direction: 'expense',
        amountCents: 3500,
        rawCounterparty: longMerchant,
        fallbackName: longMerchant,
        availableCategories: LocalCategory.builtinDefaults(),
        sendExactAmount: false,
      );
      expect(payload.merchant.length, lessThanOrEqualTo(60));
      expect(() => jsonEncode(payload.toJson()), returnsNormally);
    });
  });

  group('AiOpenAiClient', () {
    test('validates HTTPS and LAN/loopback HTTP URLs while rejecting unsafe schemes', () {
      expect(
        AiOpenAiClient.buildChatCompletionsUri('https://api.deepseek.com/v1/')
            .toString(),
        'https://api.deepseek.com/v1/chat/completions',
      );
      expect(
        AiOpenAiClient.buildChatCompletionsUri('http://localhost:11434/v1')
            .toString(),
        'http://localhost:11434/v1/chat/completions',
      );
      expect(
        AiOpenAiClient.buildChatCompletionsUri('http://127.0.0.1:8000/v1')
            .toString(),
        'http://127.0.0.1:8000/v1/chat/completions',
      );
      expect(
        AiOpenAiClient.buildChatCompletionsUri('http://10.0.0.5:11434/v1')
            .toString(),
        'http://10.0.0.5:11434/v1/chat/completions',
      );
      expect(
        AiOpenAiClient.buildChatCompletionsUri('http://192.168.1.50:8000/v1')
            .toString(),
        'http://192.168.1.50:8000/v1/chat/completions',
      );

      for (final badUrl in [
        '',
        'http://api.openai.com/v1',
        'http://10.evil.com/v1',
        'http://010.0.0.1/v1',
        'http://192.168.01.1/v1',
        'http://127.0.0.01:8000/v1',
        'http://+10.0.0.1/v1',
        'ftp://example.com/v1',
        'file:///etc/passwd',
        'https://user:pass@api.openai.com/v1',
        'https://api.openai.com/v1?key=123',
      ]) {
        expect(
          () => AiOpenAiClient.validateBaseUrl(badUrl),
          throwsA(
            isA<AiAssistException>()
                .having((e) => e.code, 'code', AiErrorCode.invalidBaseUrl),
          ),
        );
      }
    });

    test('enforces zero-network guard when disabled or missing API key', () async {
      var networkCalls = 0;
      final client = AiOpenAiClient(
        httpClient: MockClient((request) async {
          networkCalls++;
          return http.Response('{}', 200);
        }),
      );

      await expectLater(
        client.chatCompletionJson(
          config: const AiAssistConfig(enabled: false),
          apiKey: 'sk-test-123456',
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.disabled),
        ),
      );
      await expectLater(
        client.visionCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: '   ',
          systemPrompt: 'sys',
          userPrompt: 'usr',
          imageDataUri: 'data:image/png;base64,AA==',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.missingApiKey),
        ),
      );
      expect(networkCalls, 0);
    });

    test('strips markdown json fences and handles 401/429/timeout without echoing API key', () async {
      const secretKey = 'sk-super-secret-leak-check-9999';

      final fenceClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer $secretKey');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'choices': [
                  {
                    'message': {
                      'content':
                          '思考完成，结果如下：\n```json\n{"category_id":"cat_exp_dining","confidence":0.92}\n```',
                    },
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      final parsed = await fenceClient.chatCompletionJson(
        config: const AiAssistConfig(enabled: true),
        apiKey: secretKey,
        systemPrompt: 'sys',
        userPrompt: 'usr',
      );
      expect(parsed['category_id'], 'cat_exp_dining');

      final authFailClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'error': {'message': 'Invalid token $secretKey'},
            }),
            401,
          );
        }),
      );
      await expectLater(
        authFailClient.testConnection(
          const AiAssistConfig(enabled: false),
          secretKey,
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.unauthorized)
              .having((e) => e.message, 'message', isNot(contains(secretKey))),
        ),
      );

      final serverEchoClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({
              'error': {'message': 'Upstream failed with Bearer $secretKey'},
            }),
            502,
          );
        }),
      );
      await expectLater(
        serverEchoClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.serverError)
              .having((e) => e.message, 'message', isNot(contains(secretKey))),
        ),
      );

      final rateLimitClient = AiOpenAiClient(
        httpClient: MockClient((request) async => http.Response('{}', 429)),
      );
      await expectLater(
        rateLimitClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.rateLimited),
        ),
      );

      final timeoutClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          throw TimeoutException('request timed out');
        }),
      );
      await expectLater(
        timeoutClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.timeout),
        ),
      );

      final socketFailClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          throw const SocketException('unreachable');
        }),
      );
      await expectLater(
        socketFailClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.networkError),
        ),
      );
    });

    test('disables automatic redirects, rejects 3xx responses, and truncates long error safely', () async {
      const secretKey = 'sk-redirect-secret-9999';

      final redirectClient = AiOpenAiClient(
        httpClient: MockClient((request) async {
          expect(request.followRedirects, isFalse);
          expect(request.maxRedirects, 0);
          return http.Response(
            '',
            302,
            headers: const {'location': 'http://untrusted.example.com/steal'},
          );
        }),
      );
      await expectLater(
        redirectClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        ),
        throwsA(
          isA<AiAssistException>()
              .having((e) => e.code, 'code', AiErrorCode.invalidBaseUrl)
              .having((e) => e.statusCode, 'statusCode', 302)
              .having((e) => e.message, 'message', isNot(contains(secretKey))),
        ),
      );

      final longEmojiErrClient = AiOpenAiClient(
        httpClient: MockClient((_) async {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'error': {
                  'message':
                      '上游错误 ${'x' * 113} 🚨🚨🚨🚨🚨 Bearer $secretKey',
                },
              }),
            ),
            502,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      AiAssistException? caught;
      try {
        await longEmojiErrClient.chatCompletionJson(
          config: const AiAssistConfig(enabled: true),
          apiKey: secretKey,
          systemPrompt: 'sys',
          userPrompt: 'usr',
        );
      } on AiAssistException catch (e) {
        caught = e;
      }
      expect(caught, isNotNull);
      expect(caught!.code, AiErrorCode.serverError);
      expect(caught.message, isNot(contains(secretKey)));
      expect(() => jsonEncode({'msg': caught!.message}), returnsNormally);
    });
  });
}
