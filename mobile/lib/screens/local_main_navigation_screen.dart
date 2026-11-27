import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/privacy_provider.dart';
import '../providers/theme_provider.dart';
import '../services/preferences_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import '../widgets/sure_logo.dart';
import 'local_cash_flow_screen.dart';
import 'local_ledger_screen.dart';
import 'local_merchant_rules_screen.dart';
import 'log_viewer_screen.dart';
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

class _LocalMainNavigationScreenState extends State<LocalMainNavigationScreen> {
  late int _currentIndex = widget.initialIndex;
  final _cashFlowKey = GlobalKey<LocalCashFlowScreenState>();

  void _select(int index) {
    setState(() => _currentIndex = index);
    if (index == 0) {
      // Returning to the overview after an import should show fresh numbers.
      _cashFlowKey.currentState?.reload();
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
      const WechatImportScreen(showAppBar: false),
      _LocalMoreTab(onSwitchToServer: _confirmSwitchToServer),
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

class _LocalMoreTab extends StatelessWidget {
  const _LocalMoreTab({required this.onSwitchToServer});

  final VoidCallback onSwitchToServer;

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
            ],
          ),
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
                    onTap: onSwitchToServer,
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
