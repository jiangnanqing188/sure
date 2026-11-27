import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/accounts_provider.dart';
import 'providers/categories_provider.dart';
import 'providers/merchants_provider.dart';
import 'providers/tags_provider.dart';
import 'providers/transactions_provider.dart';
import 'providers/transaction_splits_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/privacy_provider.dart';
import 'screens/backend_config_screen.dart';
import 'screens/login_screen.dart';
import 'screens/biometric_lock_screen.dart';
import 'screens/local_main_navigation_screen.dart';
import 'screens/local_mode_entry_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/sso_onboarding_screen.dart';
import 'services/api_config.dart';
import 'services/connectivity_service.dart';
import 'services/log_service.dart';
import 'services/preferences_service.dart';
import 'services/telemetry_service.dart';
import 'theme/sure_theme.dart';
import 'l10n/app_localizations.dart';
import 'package:upgrader/upgrader.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.initialize();

  // Add initial log entry
  LogService.instance.info('App', 'Sure app starting...');

  // Read the mode and privacy preferences before the first frame so neither a
  // forced server screen nor a masked balance can flash.
  //
  // Local-only mode defaults amounts to plain text (a first-time user seeing
  // only `••••` reads that as a bug); server mode keeps the fail-closed
  // default of masked when the preference cannot be read.
  final localOnlyMode = await _readLocalOnlyMode();
  final serverModeSelected = await _readServerModeSelected();
  bool moneyHidden = !localOnlyMode;
  try {
    moneyHidden = await PreferencesService.instance.getMoneyHidden();
  } catch (e) {
    LogService.instance.warning(
      'App',
      'Failed to read privacy preference at startup with ${e.runtimeType}',
    );
  }

  final enableTelemetry = !localOnlyMode && serverModeSelected;
  final app = SureApp(
    moneyHidden: moneyHidden,
    localOnlyMode: localOnlyMode,
    enableTelemetry: enableTelemetry,
  );
  if (!enableTelemetry) {
    // Zero-telemetry red line: neither local-only mode nor unconfigured first
    // launch initializes the reporter, so no telemetry payload can leave the
    // device before an explicit server-mode opt-in.
    runApp(app);
    return;
  }

  await TelemetryService.instance.initialize(appRunner: () => runApp(app));
}

Future<bool> _readLocalOnlyMode() async {
  try {
    return await PreferencesService.instance.getLocalOnlyMode();
  } catch (e) {
    LogService.instance.warning(
      'App',
      'Failed to read local-only mode at startup with ${e.runtimeType}',
    );
    return false;
  }
}

Future<bool> _readServerModeSelected() async {
  try {
    return await PreferencesService.instance.getServerModeSelected();
  } catch (e) {
    LogService.instance.warning(
      'App',
      'Failed to read server-mode flag at startup with ${e.runtimeType}',
    );
    return false;
  }
}

class SureApp extends StatelessWidget {
  // Fail-closed default (masked) for the no-argument path; main() always passes
  // the persisted value explicitly.
  const SureApp({
    super.key,
    this.moneyHidden = true,
    this.localOnlyMode = false,
    this.enableTelemetry = false,
  });

  /// The persisted "hide amounts" state, read before `runApp` (see `main`).
  final bool moneyHidden;

  /// Whether the app runs the offline ledger (no server, no auth, no telemetry).
  final bool localOnlyMode;

  /// Whether optional server-mode telemetry observers may be attached.
  final bool enableTelemetry;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LogService.instance),
        ChangeNotifierProvider(create: (_) => ConnectivityService()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => CategoriesProvider()),
        ChangeNotifierProvider(create: (_) => MerchantsProvider()),
        ChangeNotifierProvider(create: (_) => TagsProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(
            create: (_) => PrivacyProvider(initialHidden: moneyHidden)),
        ChangeNotifierProxyProvider<ConnectivityService, AccountsProvider>(
          create: (_) => AccountsProvider(),
          update: (_, connectivityService, accountsProvider) {
            if (accountsProvider == null) {
              final provider = AccountsProvider();
              provider.setConnectivityService(connectivityService);
              return provider;
            } else {
              accountsProvider.setConnectivityService(connectivityService);
              return accountsProvider;
            }
          },
        ),
        ChangeNotifierProxyProvider<ConnectivityService, TransactionsProvider>(
          create: (_) => TransactionsProvider(),
          update: (_, connectivityService, transactionsProvider) {
            if (transactionsProvider == null) {
              final provider = TransactionsProvider();
              provider.setConnectivityService(connectivityService);
              return provider;
            } else {
              transactionsProvider.setConnectivityService(connectivityService);
              return transactionsProvider;
            }
          },
        ),
        ChangeNotifierProxyProvider<ConnectivityService,
            TransactionSplitsProvider>(
          create: (_) => TransactionSplitsProvider(),
          update: (_, connectivityService, splitsProvider) {
            final provider = splitsProvider ?? TransactionSplitsProvider();
            provider.setConnectivityService(connectivityService);
            return provider;
          },
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) => MaterialApp(
          onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          debugShowCheckedModeBanner: false,
          navigatorObservers: enableTelemetry
              ? TelemetryService.instance.navigatorObservers
              : const [],
          theme: SureTheme.light,
          darkTheme: SureTheme.dark,
          themeMode: themeProvider.themeMode,
          routes: {
            '/config': (context) => const BackendConfigScreen(),
            '/login': (context) => const LoginScreen(),
            '/home': (context) => const MainNavigationScreen(),
          },
          home: AppWrapper(localOnlyMode: localOnlyMode),
        ),
      ),
    );
  }
}

class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key, this.localOnlyMode = false});

  /// When true the wrapper renders the offline ledger and never touches the
  /// network: no server probe, no auth refresh, no `UpgradeAlert`.
  final bool localOnlyMode;

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> with WidgetsBindingObserver {
  bool _isCheckingConfig = true;
  bool _hasBackendUrl = false;
  bool _isLocked = false;

  /// Live local-only state. Starts from the startup preference and can flip when
  /// the user enters local mode from the entry screen or leaves it from the
  /// local "More" tab; both directions re-run the config check so the right
  /// shell is mounted.
  late bool _localOnlyMode = widget.localOnlyMode;

  /// Set once the entry screen has written the local-mode flag, so a failed
  /// re-check cannot bounce the user back to the entry screen.
  bool _enteredLocalMode = false;

  /// Whether the user has explicitly chosen the server path. Without this the
  /// seeded default URL would make the entry screen unreachable.
  bool _serverModeSelected = false;
  bool _deepLinksInitialized = false;
  StreamSubscription<Uri>? _linkSubscription;

  /// Created lazily: in local-only mode it is never constructed, so the update
  /// checker cannot reach the store from a zero-network build.
  Upgrader? _upgrader;

  Upgrader get upgrader => _upgrader ??= Upgrader(
        durationUntilAlertAgain: const Duration(days: 7),
        countryCode: 'us',
        messages: _SureUpgraderMessages(),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadServerModeSelected();
    _checkBackendConfig();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _markLockedIfEnabled();
    } else if (state == AppLifecycleState.resumed && _isLocked) {
      // Lock screen is already showing via build(); biometric auto-triggers there.
    }
  }

  Future<void> _markLockedIfEnabled() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    if (!authProvider.isAuthenticated) return;
    final enabled = await PreferencesService.instance.getBiometricEnabled();
    if (enabled && mounted) {
      setState(() => _isLocked = true);
    }
  }

  void _onUnlocked() {
    if (mounted) setState(() => _isLocked = false);
  }

  Future<void> _onLockLogout() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    await authProvider.logout();
    if (mounted) setState(() => _isLocked = false);
  }

  void _initDeepLinks() {
    if (_deepLinksInitialized) return;
    _deepLinksInitialized = true;
    final appLinks = AppLinks();

    // Handle deep link that launched the app (cold start)
    appLinks.getInitialLink().then((uri) {
      if (uri != null) {
        TelemetryService.instance.addBreadcrumb(
          'deep_links',
          'initial_link_received',
          data: {'recognized': _isSsoCallback(uri)},
        );
        _handleDeepLink(uri);
      }
    }).catchError((e, stackTrace) {
      LogService.instance.error(
        'DeepLinks',
        'Initial link failed with ${e.runtimeType}',
      );
      unawaited(TelemetryService.instance.captureHandledException(
        e,
        stackTrace,
        operation: 'deep_links.initial_link',
      ));
    });

    // Listen for deep links while app is running
    _linkSubscription = appLinks.uriLinkStream.listen(
      (uri) => _handleDeepLink(uri),
      onError: (e, stackTrace) {
        LogService.instance.error(
          'DeepLinks',
          'Link stream failed with ${e.runtimeType}',
        );
        unawaited(TelemetryService.instance.captureHandledException(
          e,
          stackTrace,
          operation: 'deep_links.stream',
        ));
      },
    );
  }

  void _handleDeepLink(Uri uri) {
    final isSsoCallback = _isSsoCallback(uri);
    TelemetryService.instance.addBreadcrumb(
      'deep_links',
      'link_received',
      data: {'recognized': isSsoCallback},
    );

    if (isSsoCallback) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      authProvider.handleSsoCallback(uri);
    }
  }

  bool _isSsoCallback(Uri uri) =>
      uri.scheme == 'sureapp' && uri.host == 'oauth';

  Future<void> _loadServerModeSelected() async {
    final selected = await PreferencesService.instance.getServerModeSelected();
    if (!mounted) return;
    setState(() => _serverModeSelected = selected);
    if (selected && !_localOnlyMode) {
      _initDeepLinks();
    }
  }

  Future<void> _enterLocalMode() async {
    // Persisted so the next cold start opens the ledger directly instead of
    // asking again; the choice is reversible from the local "More" tab.
    await PreferencesService.instance.setLocalOnlyMode(true);
    if (!mounted) return;
    setState(() {
      _localOnlyMode = true;
      _enteredLocalMode = true;
      _isLocked = false;
      _isCheckingConfig = false;
    });
  }

  Future<void> _leaveLocalMode() async {
    // Clear the flag *before* re-checking: `_checkBackendConfig` short-circuits
    // while local mode is on, so leaving it set would trap the user offline.
    await PreferencesService.instance.setLocalOnlyMode(false);
    await PreferencesService.instance.setServerModeSelected(true);
    if (!mounted) return;
    setState(() {
      _localOnlyMode = false;
      _serverModeSelected = true;
    });
    _initDeepLinks();
    await _checkBackendConfig();
  }

  Future<void> _checkBackendConfig() async {
    if (_localOnlyMode) {
      if (mounted) {
        setState(() {
          _hasBackendUrl = true;
          _isCheckingConfig = false;
        });
      }
      return;
    }
    final hasUrl = await TelemetryService.instance.traceAsync(
      'app.backend_config_check',
      'Backend configuration check',
      ApiConfig.initialize,
    );
    TelemetryService.instance.addBreadcrumb(
      'app',
      'backend_config_checked',
      data: {'configured': hasUrl},
    );
    if (mounted) {
      setState(() {
        _hasBackendUrl = hasUrl;
        _isCheckingConfig = false;
      });
    }
  }

  void _onBackendConfigSaved() {
    setState(() {
      _hasBackendUrl = true;
      _serverModeSelected = true;
    });
  }

  /// The user picked the server path from the entry screen.
  Future<void> _chooseServerMode() async {
    await PreferencesService.instance.setServerModeSelected(true);
    if (!mounted) return;
    setState(() => _serverModeSelected = true);
    _initDeepLinks();
  }

  @override
  Widget build(BuildContext context) {
    if (_isCheckingConfig) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_localOnlyMode) {
      return LocalMainNavigationScreen(
        onSwitchToServer: _leaveLocalMode,
      );
    }

    if (!_hasBackendUrl || !_serverModeSelected) {
      // Local-only is offered before the server form so a user with no server is
      // never forced through a URL prompt they cannot satisfy. Reaching the
      // server flow requires an explicit choice, which is why a seeded default
      // URL alone does not skip this screen.
      return LocalModeEntryScreen(
        hasLocalData: _enteredLocalMode,
        onEnterLocalMode: _enterLocalMode,
        onConnectServer: () {
          _chooseServerMode();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BackendConfigScreen(
                onConfigSaved: _onBackendConfigSaved,
              ),
            ),
          );
        },
      );
    }

    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        // Only show loading spinner during initial auth check
        if (authProvider.isInitializing) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (authProvider.isAuthenticated) {
          return Stack(
            children: [
              UpgradeAlert(
                upgrader: upgrader,
                showIgnore: false,
                child: const MainNavigationScreen(),
              ),
              if (_isLocked)
                BiometricLockScreen(
                  onUnlocked: _onUnlocked,
                  onLogout: _onLockLogout,
                ),
            ],
          );
        }

        // Clear stale lock state so it doesn't flash on the next login.
        if (_isLocked) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _isLocked = false);
          });
        }

        if (authProvider.ssoOnboardingPending) {
          return const SsoOnboardingScreen();
        }

        return const LoginScreen();
      },
    );
  }
}

class _SureUpgraderMessages extends UpgraderMessages {
  @override
  String get title => 'Update available';

  @override
  String get body =>
      '{{appName}} {{currentAppStoreVersion}} is now available — '
      'you have {{currentInstalledVersion}}.\n\n'
      "What's new? Check the store for release notes.";

  @override
  String get buttonTitleUpdate => 'Update now';

  @override
  String get buttonTitleLater => 'Later';

  @override
  String get releaseNotes => '';
}
