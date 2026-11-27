import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ai_assist_models.dart';
import 'preferences_service.dart';

/// Abstraction over secure key-value storage so unit tests can inject an
/// in-memory stub without touching platform Keystore channels.
abstract class AiSecretStorage {
  Future<String?> read({required String key});
  Future<void> write({required String key, required String? value});
  Future<void> delete({required String key});
}

class FlutterSecureAiSecretStorage implements AiSecretStorage {
  const FlutterSecureAiSecretStorage([
    FlutterSecureStorage? storage,
  ]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String? value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}

/// Manages non-sensitive AI configuration (`SharedPreferences` /
/// `PreferencesService`) and the provider API key (`flutter_secure_storage`).
class AiAssistConfigService {
  static const String configPrefsKey = 'ai_assist_config_v1';
  static const String apiKeyStorageKey = 'ai_assist_api_key_v1';

  static final AiAssistConfigService instance = AiAssistConfigService();

  AiAssistConfigService({
    AiSecretStorage? secretStorage,
    FlutterSecureStorage? secureStorage,
    PreferencesService? preferencesService,
    Future<SharedPreferences> Function()? preferencesProvider,
  })  : _secretStorage =
            secretStorage ?? FlutterSecureAiSecretStorage(secureStorage),
        _preferencesService = preferencesService,
        _preferencesProvider = preferencesProvider;

  final AiSecretStorage _secretStorage;
  final PreferencesService? _preferencesService;
  final Future<SharedPreferences> Function()? _preferencesProvider;

  Future<AiAssistConfig> loadConfig() async {
    try {
      final raw = await _readConfigRaw();
      if (raw == null || raw.trim().isEmpty) {
        return const AiAssistConfig();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const AiAssistConfig();
      }
      return AiAssistConfig.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      return const AiAssistConfig();
    }
  }

  Future<void> saveConfig(AiAssistConfig config) async {
    final encoded = jsonEncode(config.toJson());
    await _writeConfigRaw(encoded);
  }

  Future<String?> loadApiKey() async {
    try {
      final value = await _secretStorage.read(key: apiKeyStorageKey);
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return null;
      return trimmed;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveApiKey(String? apiKey) async {
    final trimmed = apiKey?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      await deleteApiKey();
      return;
    }
    await _secretStorage.write(key: apiKeyStorageKey, value: trimmed);
  }

  Future<void> deleteApiKey() async {
    await _secretStorage.delete(key: apiKeyStorageKey);
  }

  Future<bool> hasApiKey() async => (await loadApiKey()) != null;

  Future<String?> getMaskedApiKey() async {
    final key = await loadApiKey();
    if (key == null) return null;
    return maskApiKey(key);
  }

  Future<void> clearAll() async {
    await _writeConfigRaw(null);
    await deleteApiKey();
  }

  /// Returns a redacted display mask such as `sk-••••1234`, never exposing the
  /// secret body or echoing short keys.
  static String maskApiKey(String? apiKey) {
    final trimmed = apiKey?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 5) return '••••';
    if (trimmed.length <= 8) {
      return '••••${trimmed.substring(trimmed.length - 2)}';
    }
    if (trimmed.length == 9) {
      return '••••${trimmed.substring(trimmed.length - 4)}';
    }
    final prefix = trimmed.substring(0, 3);
    final suffix = trimmed.substring(trimmed.length - 4);
    return '$prefix••••$suffix';
  }

  Future<String?> _readConfigRaw() async {
    final provider = _preferencesProvider;
    if (provider != null) {
      final prefs = await provider();
      return prefs.getString(configPrefsKey);
    }
    return (_preferencesService ?? PreferencesService.instance)
        .getAiAssistConfigJson();
  }

  Future<void> _writeConfigRaw(String? json) async {
    final provider = _preferencesProvider;
    if (provider != null) {
      final prefs = await provider();
      if (json == null || json.isEmpty) {
        await prefs.remove(configPrefsKey);
      } else {
        await prefs.setString(configPrefsKey, json);
      }
      return;
    }
    await (_preferencesService ?? PreferencesService.instance)
        .setAiAssistConfigJson(json);
  }
}
