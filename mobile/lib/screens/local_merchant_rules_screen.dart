import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/local_category.dart';
import '../models/merchant_rule.dart';
import '../services/log_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';

/// Merchant memory management: the rules created when a user changes a
/// transaction's category with "remember this merchant" checked.
class LocalMerchantRulesScreen extends StatefulWidget {
  const LocalMerchantRulesScreen({super.key, this.importService});

  final WechatImportService? importService;

  @override
  State<LocalMerchantRulesScreen> createState() =>
      _LocalMerchantRulesScreenState();
}

class _LocalMerchantRulesScreenState extends State<LocalMerchantRulesScreen> {
  late final WechatImportService _service;
  List<MerchantRule> _rules = const [];
  Map<String, String> _categoryNames = const {};
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _service = widget.importService ?? WechatImportService();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final rules = await _service.getMerchantRules();
      final categories = await _service.getLocalCategories();
      if (!mounted) return;
      setState(() {
        _rules = rules;
        _categoryNames = {
          for (final LocalCategory c in categories) c.id: c.name,
        };
        _loading = false;
      });
    } catch (e) {
      LogService.instance.warning(
        'MerchantRules',
        'Failed to load rules with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _delete(MerchantRule rule) async {
    try {
      await _service.deleteMerchantRule(rule.id);
      await _load();
    } catch (e) {
      LogService.instance.warning(
        'MerchantRules',
        'Failed to delete rule with ${e.runtimeType}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;

    return Scaffold(
      appBar: AppBar(title: Text(l.localMoreImportRules)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            listBottomPadding(context),
          ),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: SureSpacing.huge),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_failed)
              SureCard(
                child: Column(
                  children: [
                    SureIcon(
                      SureIcons.circleAlert,
                      size: SureIconSize.xxl,
                      color: palette.destructive,
                    ),
                    const SizedBox(height: SureSpacing.lg),
                    SureButton(label: l.commonTryAgain, onPressed: _load),
                  ],
                ),
              )
            else if (_rules.isEmpty)
              SureCard(
                child: Column(
                  children: [
                    SureIcon(
                      SureIcons.tag,
                      size: SureIconSize.xxl,
                      color: palette.textSubdued,
                    ),
                    const SizedBox(height: SureSpacing.lg),
                    Text(
                      l.localMoreImportRulesSubtitle,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: palette.textSecondary),
                    ),
                  ],
                ),
              )
            else
              SureListGroup(
                header: l.localMoreImportRules,
                children: [
                  for (final rule in _rules) _buildRow(context, rule),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, MerchantRule rule) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final categoryName =
        _categoryNames[rule.categoryId] ?? rule.categoryId;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: 14,
      ),
      child: Row(
        children: [
          SureIcon(
            SureIcons.tag,
            size: SureIconSize.md,
            color: palette.textSubdued,
          ),
          const SizedBox(width: SureSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rule.normalizedMerchant,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: SureTokens.weightMedium),
                ),
                const SizedBox(height: 2),
                Text(
                  categoryName,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ],
            ),
          ),
          SureButton(
            label: AppLocalizations.of(context).commonDelete,
            onPressed: () => _delete(rule),
            variant: SureButtonVariant.ghost,
            size: SureButtonSize.sm,
          ),
        ],
      ),
    );
  }
}
