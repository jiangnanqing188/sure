import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/auto_capture_models.dart';
import '../models/wechat_bill_models.dart';
import '../providers/privacy_provider.dart';
import '../providers/theme_provider.dart';
import '../services/ai_assist_config_service.dart';
import '../services/ai_category_suggestion_service.dart';
import '../services/android_auto_capture_service.dart';
import '../services/cn_bank_import_service.dart';
import '../services/log_service.dart';
import '../services/preferences_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../widgets/ai_assist_status_badge.dart';
import '../widgets/local_status_badge.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_logo.dart';
import 'ai_assist_entry.dart';
import 'ai_assist_settings_screen.dart';
import 'ai_suggestion_review_screen.dart';
import 'auto_capture_screen.dart';
import 'local_cash_flow_screen.dart';
import 'local_ledger_screen.dart';
import 'local_merchant_rules_screen.dart';
import 'log_viewer_screen.dart';
import 'wechat_import_preview_screen.dart';
import 'wechat_import_screen.dart';

/// Local-only shell: three destinations (Overview / Import / More) with the
/// module 1 pages behind them. Mirrors `MainNavigationScreen`'s chrome so the
/// two modes feel like one app, but makes no network calls.
class LocalMainNavigationScreen extends StatefulWidget {
  const LocalMainNavigationScreen({
    super.key,
    required this.onSwitchToServer,
    this.initialIndex = 0,
  });

  /// Leaves local-only mode for the server configuration flow.
  final VoidCallback onSwitchToServer;

  final int initialIndex;

  @override
  State<LocalMainNavigationScreen> createState() =>
      _LocalMainNavigationScreenState();
}

class _LocalMainNavigationScreenState extends State<LocalMainNavigationScreen>
    with WidgetsBindingObserver {
  late int _currentIndex = widget.initialIndex;
  final _cashFlowKey = GlobalKey<LocalCashFlowScreenState>();
  final _importKey = GlobalKey<WechatImportScreenState>();
  final _moreKey = GlobalKey<_LocalMoreTabState>();
  final _wechatImportService = WechatImportService();
  final _bankImportService = CnBankImportService();
  StreamSubscription<SharedBillPayload>? _sharedFileSub;
  StreamSubscription<NotificationIngestResult>? _ingestSub;
  bool _handlingSharedFile = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final autoCapture = AndroidAutoCaptureService.instance;
    autoCapture.attachNativeListeners();
    _sharedFileSub = autoCapture.sharedFileStream.listen(_handleSharedBill);
    _ingestSub = autoCapture.ingestStream.listen((result) {
      if (result.insertedCount > 0 && mounted) {
        _cashFlowKey.currentState?.reload();
      }
    });
    unawaited(_bootstrapAutoCapture());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sharedFileSub?.cancel();
    _ingestSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_drainNativeNotifications());
    }
  }

  Future<void> _bootstrapAutoCapture() async {
    await _drainNativeNotifications();
    final pending =
        await AndroidAutoCaptureService.instance.consumePendingSharedFile();
    if (pending != null && mounted) {
      await _handleSharedBill(pending);
    }
  }

  Future<void> _drainNativeNotifications() async {
    final result =
        await AndroidAutoCaptureService.instance.drainAndIngestNativeQueue();
    if (result.insertedCount > 0 && mounted) {
      _cashFlowKey.currentState?.reload();
    }
  }

  Future<void> _handleSharedBill(SharedBillPayload payload) async {
    if (_handlingSharedFile || !mounted) return;
    _handlingSharedFile = true;
    try {
      WechatImportPreview preview;
      try {
        preview = await _wechatImportService.buildPreview(
          bytes: payload.bytes,
          fileName: payload.name,
        );
      } on WechatParseException catch (e) {
        if (e.code != WechatParseErrorCode.headerNotFound) rethrow;
        // Automatically fall back to CN bank statement parser when a shared
        // file is a bank CSV/XLSX rather than a WeChat bill.
        preview = await _bankImportService.buildPreview(
          bytes: payload.bytes,
          fileName: payload.name,
        );
      }
      if (!mounted) return;
      final committed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => WechatImportPreviewScreen(
            preview: preview,
            importService: _wechatImportService,
            bankImportService: _bankImportService,
          ),
        ),
      );
      if (committed == true && mounted) {
        _cashFlowKey.currentState?.reload();
      }
    } on WechatParseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      LogService.instance.warning(
        'AutoCapture',
        'Shared bill import failed: ${e.runtimeType}',
      );
    } finally {
      _handlingSharedFile = false;
    }
  }

  void _select(int index) {
    setState(() => _currentIndex = index);
    switch (index) {
      case 0:
        // Returning to the overview after an import should show fresh numbers.
        _cashFlowKey.currentState?.reload();
      case 1:
        // The AI status card is edited on the "More" tab; IndexedStack keeps
        // this tab alive, so it has to re-read the config on entry.
        _importKey.currentState?.reloadAiState();
      case 2:
        // AI can be enabled from the import tab and bills imported from the
        // others; the unclassified badge and status pill would otherwise show
        // whatever was true when the app started.
        _moreKey.currentState?.reloadAiState();
    }
  }

  Future<void> _confirmSwitchToServer() async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.localModeSwitchToServer),
        content: Text(l.localModeConnectServerSubtitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.commonCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.localModeConnectServerButton),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await PreferencesService.instance.setLocalOnlyMode(false);
    if (!mounted) return;
    // The callback flips the app-level mode; the wrapper rebuilds into the
    // server flow on the next frame.
    widget.onSwitchToServer();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final hidden = context.watch<PrivacyProvider>().hidden;

    final screens = <Widget>[
      LocalCashFlowScreen(
        key: _cashFlowKey,
        onImportRequested: () => _select(1),
        // The shell owns the top bar, so the tab body must not add a second one.
        showAppBar: false,
      ),
      WechatImportScreen(key: _importKey, showAppBar: false),
      _LocalMoreTab(key: _moreKey, onSwitchToServer: _confirmSwitchToServer),
    ];

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 60,
        titleSpacing: 0,
        title: Row(
          children: [
            const SizedBox(width: SureSpacing.lg),
            // The wordmark is wider than it is tall; a fixed square keeps the
            // AppBar from squeezing it (same treatment as the server shell).
            const SizedBox(
              width: 60,
              height: 60,
              child: Padding(
                padding: EdgeInsets.only(top: 12, left: 12),
                child: SureLogo(),
              ),
            ),
            const SizedBox(width: SureSpacing.md),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: SureSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: palette.surfaceInset,
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Text(
                l.localModeBadge,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: palette.textSecondary,
                      fontWeight: SureTokens.weightMedium,
                    ),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: SureSpacing.md),
            child: IconButton(
              onPressed: () => context.read<PrivacyProvider>().toggle(),
              icon: Icon(
                hidden
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
              tooltip: l.settingsPrivacyHideAmountsLabel,
            ),
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _select,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: l.navLocalOverview,
          ),
          NavigationDestination(
            icon: const Icon(Icons.upload_outlined),
            selectedIcon: const Icon(Icons.upload),
            label: l.navLocalImport,
          ),
          NavigationDestination(
            icon: const Icon(Icons.more_horiz),
            selectedIcon: const Icon(Icons.more_horiz),
            label: l.navMore,
          ),
        ],
      ),
    );
  }
}

class _LocalMoreTab extends StatefulWidget {
  const _LocalMoreTab({super.key, required this.onSwitchToServer});

  final VoidCallback onSwitchToServer;

  @override
  State<_LocalMoreTab> createState() => _LocalMoreTabState();
}

class _LocalMoreTabState extends State<_LocalMoreTab> {
  AiAssistConfig _aiConfig = const AiAssistConfig();
  int _unclassifiedCount = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAiState());
  }

  Future<void> reloadAiState() => _loadAiState();

  Future<void> _loadAiState() async {
    final config = await AiAssistConfigService.instance.loadConfig();
    var pending = 0;
    try {
      pending = (await AiCategorySuggestionService()
              .loadUnclassifiedTransactions(limit: 500))
          .length;
    } catch (_) {
      pending = 0;
    }
    if (!mounted) return;
    setState(() {
      _aiConfig = config;
      _unclassifiedCount = pending;
    });
  }

  Future<void> _openAiPage(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    if (!mounted) return;
    await _loadAiState();
  }

  Future<void> _openReceiptScan() async {
    await openAiReceiptScan(context);
    if (!mounted) return;
    await _loadAiState();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(SureSpacing.xl),
        children: [
          SureListGroup(
            children: [
              SureListRow(
                leading: _iconBadge(context, SureIcons.receipt),
                title: l.localLedgerTitle,
                showChevron: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LocalLedgerScreen(),
                  ),
                ),
              ),
              SureListRow(
                leading: _iconBadge(context, SureIcons.tag),
                title: l.localMoreImportRules,
                subtitle: l.localMoreImportRulesSubtitle,
                showChevron: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LocalMerchantRulesScreen(),
                  ),
                ),
              ),
              SureListRow(
                leading: _iconBadge(context, SureIcons.smartphone),
                title: 'Android 自动记账采集',
                subtitle: '通知栏实时监听 · 系统分享一键导入',
                showChevron: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AutoCaptureScreen(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xl),
          _buildAiGroup(context),
          const SizedBox(height: SureSpacing.xl),
          Consumer<ThemeProvider>(
            builder: (context, themeProvider, _) {
              final themeSubtitle = switch (themeProvider.themeMode) {
                ThemeMode.light => l.settingsThemeLight,
                ThemeMode.dark => l.settingsThemeDark,
                ThemeMode.system => l.settingsThemeSystem,
              };
              return SureListGroup(
                children: [
                  SureListRow(
                    leading: _iconBadge(context, SureIcons.slidersHorizontal),
                    title: l.settingsThemeLabel,
                    subtitle: themeSubtitle,
                    showChevron: true,
                    onTap: () => _showThemePicker(context, themeProvider),
                  ),
                  SureListRow(
                    leading: _iconBadge(context, SureIcons.bookOpen),
                    title: l.settingsDebugLogs,
                    subtitle: l.settingsDebugLogsSubtitle,
                    showChevron: true,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LogViewerScreen(),
                      ),
                    ),
                  ),
                  SureListRow(
                    leading: _iconBadge(context, SureIcons.cloudCheck),
                    title: l.localMoreServer,
                    subtitle: l.localMoreServerSubtitle,
                    showChevron: true,
                    onTap: widget.onSwitchToServer,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: SureSpacing.xl),
          SureCard(
            elevated: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SureIcon(
                  SureIcons.circleCheck,
                  size: SureIconSize.sm,
                  color: palette.success,
                ),
                const SizedBox(width: SureSpacing.sm),
                Expanded(
                  child: Text(
                    l.localModePrivacyFooter,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiGroup(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final statusBadge = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 128),
      child: AiAssistStatusBadge(config: _aiConfig),
    );

    return SureListGroup(
      header: l.aiMoreSectionTitle,
      children: [
        SureListRow(
          leading: _iconBadge(context, SureIcons.sparkles),
          title: l.aiMoreSettingsTitle,
          subtitle: l.aiMoreSettingsSubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              statusBadge,
              const SizedBox(width: SureSpacing.xs),
              SureIcon(
                SureIcons.chevronRight,
                size: SureIconSize.md,
                color: palette.textSubdued,
              ),
            ],
          ),
          onTap: () => _openAiPage(const AiAssistSettingsScreen()),
        ),
        SureListRow(
          leading: _iconBadge(context, SureIcons.tag),
          title: l.aiMoreReviewTitle,
          subtitle: l.aiMoreReviewSubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_unclassifiedCount > 0) ...[
                LocalStatusBadge(
                  label: l.aiMoreReviewCountBadge(_unclassifiedCount),
                  tone: LocalBadgeTone.warning,
                ),
                const SizedBox(width: SureSpacing.xs),
              ],
              SureIcon(
                SureIcons.chevronRight,
                size: SureIconSize.md,
                color: palette.textSubdued,
              ),
            ],
          ),
          onTap: () => _openAiPage(const AiSuggestionReviewScreen()),
        ),
        SureListRow(
          leading: _iconBadge(context, SureIcons.camera),
          title: l.aiMoreScanTitle,
          subtitle: l.aiMoreScanSubtitle,
          showChevron: true,
          onTap: _openReceiptScan,
        ),
      ],
    );
  }

  Future<void> _showThemePicker(
    BuildContext context,
    ThemeProvider themeProvider,
  ) async {
    final l = AppLocalizations.of(context);
    final selected = await showDialog<ThemeMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.settingsThemeLabel),
        children: [
          for (final entry in <(ThemeMode, String)>[
            (ThemeMode.system, l.settingsThemeSystem),
            (ThemeMode.light, l.settingsThemeLight),
            (ThemeMode.dark, l.settingsThemeDark),
          ])
            RadioListTile<ThemeMode>(
              value: entry.$1,
              groupValue: themeProvider.themeMode,
              title: Text(entry.$2),
              onChanged: (mode) => Navigator.pop(ctx, mode),
            ),
        ],
      ),
    );
    if (selected != null) {
      await themeProvider.setThemeMode(selected);
    }
  }

  Widget _iconBadge(BuildContext context, String icon) {
    final palette = SureColors.of(context).palette;
    return Container(
      padding: const EdgeInsets.all(SureSpacing.md),
      decoration: BoxDecoration(
        color: palette.surfaceInset,
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: SureIcon(icon, size: SureIconSize.md, color: palette.textPrimary),
    );
  }
}
