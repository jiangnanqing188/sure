import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sure_mobile/main.dart';
import 'package:sure_mobile/services/preferences_service.dart';

/// Verifies the local-only entry wiring in `main.dart`: `SureApp` with
/// `localOnlyMode: true` must reach the three-tab local shell without a server
/// URL, without a login screen and without touching the network.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({'local_only_mode': true});
    PreferencesService.resetForTest();
    // `AppWrapper` wires deep links whenever the server path is active; without
    // these mocks the plugin channel throws MissingPluginException into the
    // test binding and fails an otherwise passing assertion.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.llfbandit.app_links/methods'),
      (call) async => call.method == 'getInitialLink' ? null : null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(
        onListen: (arguments, sink) {},
        onCancel: (arguments) {},
      ),
    );
  });

  testWidgets('local-only mode mounts the offline shell, not the server form',
      (tester) async {
    await tester.pumpWidget(const SureApp(localOnlyMode: true));

    // ApiConfig + the config check are async; pump until the shell is up.
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.text('Local Mode'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    // No server configuration form and no login form in this mode.
    expect(find.text('Sure server URL'), findsNothing);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('entering local mode persists the choice for the next launch',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    PreferencesService.resetForTest();

    await tester.pumpWidget(const SureApp(localOnlyMode: false));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    // No server configured: the entry screen offers local mode first.
    expect(find.text('Start Local Ledger'), findsOneWidget);

    await tester.tap(find.text('Start Local Ledger'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    expect(find.text('Local Mode'), findsOneWidget);
    expect(
      await tester.runAsync(
        () => PreferencesService.instance.getLocalOnlyMode(),
      ),
      isTrue,
      reason: 'the choice must survive a cold start',
    );
  });

  testWidgets('leaving local mode returns to the server flow, not a dead end',
      (tester) async {
    await tester.pumpWidget(const SureApp(localOnlyMode: true));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('More'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));

    // The optional AI group pushes the settings group down; scroll the More tab
    // to the end before reaching the server row.
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.text('Connect Sure Server'));
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.text('Configure Server & Sign In'));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    // Leaving must land on the server path (config form / login), never back on
    // the local shell.
    expect(find.text('Local Mode'), findsNothing);
    expect(
      await tester.runAsync(
        () => PreferencesService.instance.getLocalOnlyMode(),
      ),
      isFalse,
    );
  });

  testWidgets('local shell switches between overview, import and more',
      (tester) async {
    await tester.pumpWidget(const SureApp(localOnlyMode: true));
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }

    final destinations = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(destinations.destinations.length, 3);

    Future<void> tapDestination(String label) async {
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text(label),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    await tapDestination('Import');
    // The shell owns the top bar, so the tab body shows its picker card instead.
    expect(find.text('Choose a local WeChat bill file'), findsOneWidget);
    expect(find.text('Choose Bill File'), findsOneWidget);

    await tapDestination('More');
    expect(find.text('All Transactions'), findsOneWidget);
    expect(find.text('Merchant Rules'), findsOneWidget);
    // The optional AI group sits between the two groups, so the settings group
    // starts below the fold on the test surface.
    await tester.scrollUntilVisible(
      find.text('Theme'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Debug Logs'), findsOneWidget);
  });
}
