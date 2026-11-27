import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/l10n/app_localizations.dart';
import 'package:sure_mobile/providers/privacy_provider.dart';
import 'package:sure_mobile/screens/local_cash_flow_screen.dart';
import 'package:sure_mobile/screens/local_ledger_screen.dart';
import 'package:sure_mobile/services/database_helper.dart';
import 'package:sure_mobile/services/local_cash_flow_service.dart';
import 'package:sure_mobile/services/preferences_service.dart';
import 'package:sure_mobile/services/wechat_import_service.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_card.dart';
import 'package:sure_mobile/widgets/sure_list_group.dart';

/// On-device finding: with a 3-button Android navigation bar (~48dp) the last
/// card of a screen whose `Scaffold` draws no bottom bar slid underneath the
/// system bar. `Scaffold` strips the bottom inset from the body only when it
/// has a bottom navigation bar or footer, and a `ListView` with an explicit
/// `padding` never adds the inset itself, so such a screen has to fold
/// `MediaQuery.padding.bottom` into its list padding.
///
/// Both cases scroll to the true end of a list long enough to be scrollable,
/// then measure the last card against the navigation-bar strip.
const double _navBarInset = 48;
const double _screenHeight = 800;
const double _dpr = 3;

/// 40 rows: far more than one 360x800 viewport, so the list really does scroll
/// and its end position is decided by the list padding, not by content height.
String _csv(int rows) {
  final buffer = StringBuffer(
    '交易时间,交易类型,交易对方,商品,收/支,金额(元),支付方式,当前状态,交易单号,商户单号,备注\r\n',
  );
  for (var i = 0; i < rows; i++) {
    final day = 26 - (i % 20);
    final minute = i % 60;
    buffer.write(
      '2026-11-${day.toString().padLeft(2, '0')} 12:${minute.toString().padLeft(2, '0')}:00,'
      '商户消费,商户$i,商品$i,支出,¥${(10 + i)}.50,零钱,支付成功,'
      '4200002381920192837465${(1000 + i)},/,/\r\n',
    );
  }
  return buffer.toString();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late Directory tempDir;
  late DatabaseHelper dbHelper;
  late LocalCashFlowService cashFlow;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();
    tempDir = Directory.systemTemp.createTempSync('bottom_inset_');
    dbHelper = DatabaseHelper.isolated();
    await dbHelper.openAtPathForTest(
      p.join(tempDir.path, 'inset.db'),
      factory: databaseFactoryFfi,
    );
    final importService = WechatImportService(dbHelper: dbHelper);
    cashFlow = LocalCashFlowService(dbHelper: dbHelper);
    final preview = await importService.buildPreview(
      bytes: Uint8List.fromList(utf8.encode(_csv(40))),
      fileName: 'wechat.csv',
    );
    await importService.commitImportBatch(preview);
  });

  tearDown(() async {
    await dbHelper.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, _screenHeight) * _dpr;
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(bottom: _navBarInset * _dpr);
    tester.view.viewPadding = const FakeViewPadding(bottom: _navBarInset * _dpr);
    addTearDown(tester.view.reset);
  }

  Widget wrap(Widget child) {
    return ChangeNotifierProvider<PrivacyProvider>(
      create: (_) => PrivacyProvider(initialHidden: false),
      child: MaterialApp(
        theme: SureTheme.light,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  /// Scrolls the screen's list to its maximum extent, so the bottom edge of the
  /// last card is decided purely by the list's own bottom padding. A list
  /// shorter than the viewport simply stays where it is (extent 0); the
  /// measurement below still catches content that reaches into the nav-bar
  /// strip.
  Future<void> scrollToEnd(WidgetTester tester) async {
    final scrollable = tester.state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final position = scrollable.position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
  }

  /// Bottom edge of the lowest card or list row currently laid out, in logical
  /// pixels.
  double lowestCardBottom(WidgetTester tester) {
    final finders = <Finder>[
      find.byType(SureCard),
      find.byType(SureListGroup),
    ];
    var lowest = 0.0;
    for (final finder in finders) {
      for (final element in finder.evaluate()) {
        final box = element.renderObject as RenderBox?;
        if (box == null || !box.hasSize || !box.attached) continue;
        final bottom = box.localToGlobal(Offset.zero).dy + box.size.height;
        if (bottom > lowest) lowest = bottom;
      }
    }
    expect(lowest, greaterThan(0), reason: 'no card found to measure');
    return lowest;
  }

  void expectClearOfNavBar(WidgetTester tester, String screen) {
    expect(
      lowestCardBottom(tester),
      lessThanOrEqualTo(_screenHeight - _navBarInset),
      reason: '$screen: last card sits under the $_navBarInset dp nav bar',
    );
  }

  testWidgets('ledger list ends above the navigation bar', (tester) async {
    phone(tester);
    await tester.pumpWidget(wrap(LocalLedgerScreen(cashFlowService: cashFlow)));
    await settle(tester);

    await scrollToEnd(tester);
    expectClearOfNavBar(tester, 'ledger');
  });

  testWidgets('overview list ends above the navigation bar', (tester) async {
    phone(tester);
    await tester.pumpWidget(wrap(
      LocalCashFlowScreen(
        initialMonth: DateTime(2026, 11),
        cashFlowService: cashFlow,
      ),
    ));
    await settle(tester);

    await scrollToEnd(tester);
    expectClearOfNavBar(tester, 'overview');
  });
}
