import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/screens/auto_capture_screen.dart';
import 'package:sure_mobile/services/android_auto_capture_service.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/theme/sure_tokens.dart';

/// On-device finding: on the Android auto-capture page, before notification
/// access is granted, the master switch and its two sub-toggles were nearly
/// invisible on the white card — M3's disabled switch is a 12% `onSurface`
/// outline over a near-white track with a 38% knob, and the sub-toggles are
/// additionally disabled while the master switch is off.
///
/// This renders the real screen and asserts the switches actually in it pick up
/// the Sure switch theme (a screen that pinned its own switch colors would slip
/// past the theme-level test).
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(inMemoryDatabasePath);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  testWidgets('disabled sub-toggles on the auto-capture page use the visible '
      'Sure switch theme', (tester) async {
    tester.view.physicalSize = const Size(360, 800) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: SureTheme.light,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: AutoCaptureScreen(
          autoCaptureService: AndroidAutoCaptureService(dbHelper: dbHelper),
          importService: WechatImportService(dbHelper: dbHelper),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    final tiles = tester
        .widgetList<SwitchListTile>(find.byType(SwitchListTile))
        .toList();
    expect(tiles.length, 3,
        reason: 'master switch plus the WeChat and bank sub-toggles');
    // Master is off by default, so both sub-toggles are inert.
    final disabledTiles = tiles.where((t) => t.onChanged == null).toList();
    expect(disabledTiles.length, 2,
        reason: 'sub-toggles must be disabled while the master switch is off');

    // Read the theme the rendered switches actually resolve against.
    final switchContext = tester.element(find.byType(SwitchListTile).last);
    final switchTheme = SwitchTheme.of(switchContext);
    const disabled = {WidgetState.disabled};

    expect(
      switchTheme.trackColor?.resolve(disabled),
      SureTokens.light.surfaceInset,
      reason: 'disabled track must be a filled pill, not near-transparent',
    );
    expect(
      switchTheme.thumbColor?.resolve(disabled),
      SureTokens.light.textSubdued,
      reason: 'disabled knob must be a readable grey',
    );
    expect(
      switchTheme.trackOutlineColor?.resolve(disabled),
      SureTokens.light.textSecondary,
      reason: 'disabled switch still needs its outline to read as a control',
    );
  });
}
