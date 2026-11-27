import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static const _groupByTypeKey = 'dashboard_group_by_type';
  static const _biometricEnabledKey = 'biometric_enabled';
  static const _showCategoryFilterKey = 'dashboard_show_category_filter';
  static const _themeModeKey = 'theme_mode';
  static const _moneyHiddenKey = 'privacy_money_hidden';
  static const _localOnlyModeKey = 'local_only_mode';
  static const _serverModeKey = 'server_mode_selected';
  static const _aiAssistConfigKey = 'ai_assist_config_v1';

  static PreferencesService? _instance;
  SharedPreferences? _prefs;

  PreferencesService._();

  static PreferencesService get instance {
    _instance ??= PreferencesService._();
    return _instance!;
  }

  /// Drops the cached instance (and its cached [SharedPreferences]) so tests
  /// can re-read values from freshly mocked storage. Test-only.
  @visibleForTesting
  static void resetForTest() {
    _instance = null;
  }

  Future<SharedPreferences> get _preferences async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<bool> getGroupByType() async {
    final prefs = await _preferences;
    return prefs.getBool(_groupByTypeKey) ?? false;
  }

  Future<void> setGroupByType(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_groupByTypeKey, value);
  }

  Future<bool> getBiometricEnabled() async {
    final prefs = await _preferences;
    return prefs.getBool(_biometricEnabledKey) ?? false;
  }

  Future<void> setBiometricEnabled(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_biometricEnabledKey, value);
  }

  Future<bool> getShowCategoryFilter() async {
    final prefs = await _preferences;
    return prefs.getBool(_showCategoryFilterKey) ?? false;
  }

  Future<void> setShowCategoryFilter(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_showCategoryFilterKey, value);
  }

  /// Whether money values are masked app-wide ("privacy mode"). Default false.
  Future<bool> getMoneyHidden() async {
    final prefs = await _preferences;
    return prefs.getBool(_moneyHiddenKey) ?? false;
  }

  Future<void> setMoneyHidden(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_moneyHiddenKey, value);
  }

  /// Returns 'light', 'dark', or 'system' (default).
  Future<String> getThemeMode() async {
    final prefs = await _preferences;
    return prefs.getString(_themeModeKey) ?? 'system';
  }

  Future<void> setThemeMode(String mode) async {
    final prefs = await _preferences;
    await prefs.setString(_themeModeKey, mode);
  }

  /// Whether the app is running in standalone Android local-only mode.
  Future<bool> getLocalOnlyMode() async {
    final prefs = await _preferences;
    return prefs.getBool(_localOnlyModeKey) ?? false;
  }

  Future<void> setLocalOnlyMode(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_localOnlyModeKey, value);
  }

  /// Whether the user explicitly chose the server path.
  ///
  /// `ApiConfig.initialize` seeds a default URL on first launch, so a stored URL
  /// cannot tell "the user picked a server" from "nothing was chosen yet". This
  /// explicit flag is what keeps the local-mode entry screen reachable.
  Future<bool> getServerModeSelected() async {
    final prefs = await _preferences;
    return prefs.getBool(_serverModeKey) ?? false;
  }

  Future<void> setServerModeSelected(bool value) async {
    final prefs = await _preferences;
    await prefs.setBool(_serverModeKey, value);
  }

  /// Raw JSON string for non-sensitive Phase 4B AI assist configuration
  /// (never contains API keys; secrets stay in FlutterSecureStorage).
  Future<String?> getAiAssistConfigJson() async {
    final prefs = await _preferences;
    return prefs.getString(_aiAssistConfigKey);
  }

  Future<void> setAiAssistConfigJson(String? json) async {
    final prefs = await _preferences;
    if (json == null || json.isEmpty) {
      await prefs.remove(_aiAssistConfigKey);
      return;
    }
    await prefs.setString(_aiAssistConfigKey, json);
  }
}
