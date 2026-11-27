import 'package:flutter/material.dart';

import '../models/auto_capture_models.dart';
import '../models/offline_transaction.dart';
import '../services/android_auto_capture_service.dart';
import '../services/notification_transaction_parser.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import 'local_transaction_detail_sheet.dart';

/// Module 2 Android auto-capture management screen:
/// - NotificationListenerService permission & toggle (WeChat Pay + CN Banks)
/// - System "Share to Sure" bill import instructions
/// - Live offline notification parser simulator & recent captured entries
class AutoCaptureScreen extends StatefulWidget {
  const AutoCaptureScreen({
    super.key,
    this.autoCaptureService,
    this.importService,
  });

  final AndroidAutoCaptureService? autoCaptureService;
  final WechatImportService? importService;

  @override
  State<AutoCaptureScreen> createState() => _AutoCaptureScreenState();
}

class _AutoCaptureScreenState extends State<AutoCaptureScreen>
    with WidgetsBindingObserver {
  late final AndroidAutoCaptureService _service;
  late final WechatImportService _importService;

  bool _loading = true;
  bool _permissionGranted = false;
  AutoCaptureConfig _config = const AutoCaptureConfig();
  List<OfflineTransaction> _recentCaptured = const [];
  bool _syncingQueue = false;

  final TextEditingController _sampleController = TextEditingController(
    text: '微信支付凭证：已支付¥32.50，收款方：瑞幸咖啡(中关村店)',
  );
  ParsedNotificationTransaction? _previewParsed;
  bool _simulating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _service = widget.autoCaptureService ?? AndroidAutoCaptureService.instance;
    _importService = widget.importService ?? WechatImportService();
    _loadState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sampleController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadState();
    }
  }

  Future<void> _loadState() async {
    final granted = await _service.isNotificationListenerEnabled();
    final cfg = await _service.getConfig();
    final recent = await _service.getRecentCapturedTransactions();
    if (!mounted) return;
    setState(() {
      _permissionGranted = granted;
      _config = cfg;
      _recentCaptured = recent;
      _loading = false;
    });
  }

  Future<void> _updateConfig(AutoCaptureConfig next) async {
    setState(() => _config = next);
    await _service.setConfig(next);
  }

  Future<void> _syncQueueNow() async {
    if (_syncingQueue) return;
    setState(() => _syncingQueue = true);
    try {
      final result = await _service.drainAndIngestNativeQueue();
      final recent = await _service.getRecentCapturedTransactions();
      if (!mounted) return;
      setState(() => _recentCaptured = recent);
      final msg = result.insertedCount > 0
          ? '已同步入账 ${result.insertedCount} 笔通知流水'
          : '当前无新的待入账通知';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _syncingQueue = false);
    }
  }

  Future<void> _simulateParseAndIngest({required bool commit}) async {
    final text = _sampleController.text.trim();
    if (text.isEmpty) return;
    final isWechat = text.contains('微信');
    final raw = CapturedNotificationRaw(
      id: 'sim_${DateTime.now().millisecondsSinceEpoch}',
      packageName: isWechat ? 'com.tencent.mm' : 'cmb.pb',
      appLabel: isWechat ? '微信' : '银行通知',
      title: isWechat ? '微信支付' : '动账通知',
      text: text,
      postTimeMs: DateTime.now().millisecondsSinceEpoch,
    );
    final parsed = NotificationTransactionParser.parse(raw);
    setState(() => _previewParsed = parsed);
    if (parsed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('未识别为有效动账通知（已自动过滤非交易文本）')),
      );
      return;
    }
    if (!commit || _simulating) return;

    setState(() => _simulating = true);
    try {
      final res = await _service.ingestNotifications([raw]);
      final recent = await _service.getRecentCapturedTransactions();
      if (!mounted) return;
      setState(() => _recentCaptured = recent);
      final msg = res.insertedCount > 0
          ? '已模拟入账：${parsed.displayName} ${LocalMoneyFormat.plain(parsed.amountCents)}'
          : res.skippedOfficialAlignedCount > 0
              ? '库内已有对应正式账单，已自动跳过防重'
              : '相同通知已存在，已自动去重';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _simulating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Android 自动记账采集')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadState,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  SureSpacing.xl,
                  SureSpacing.md,
                  SureSpacing.xl,
                  listBottomPadding(context),
                ),
                children: [
                  _buildNotificationCard(context, theme),
                  const SizedBox(height: SureSpacing.xl),
                  _buildShareGuideCard(context, theme),
                  const SizedBox(height: SureSpacing.xl),
                  _buildSimulatorCard(context, theme),
                  const SizedBox(height: SureSpacing.xl),
                  _buildRecentSection(context, theme),
                ],
              ),
            ),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    ThemeData theme,
  ) {
    final palette = SureColors.of(context).palette;
    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SureIcon(
                SureIcons.smartphone,
                size: SureIconSize.md,
                color: palette.textPrimary,
              ),
              const SizedBox(width: SureSpacing.md),
              Expanded(
                child: Text(
                  '通知栏实时自动记账',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: SureSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: _permissionGranted
                      ? palette.success.withValues(alpha: 0.14)
                      : palette.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                ),
                child: Text(
                  _permissionGranted ? '已授权' : '待授权',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color:
                        _permissionGranted ? palette.success : palette.warning,
                    fontWeight: SureTokens.weightMedium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.sm),
          Text(
            '离线监听微信支付凭证与国内银行动账通知，自动分类写入本机数据库；后续导入正式账单时自动对齐单号，绝不双倍记账。',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.lg),
          if (!_permissionGranted) ...[
            SureButton(
              label: '前往开启通知使用权',
              onPressed: () => _service.openNotificationListenerSettings(),
              fullWidth: true,
            ),
            const SizedBox(height: SureSpacing.md),
          ],
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('启用通知栏自动记账'),
            subtitle: const Text('仅过滤微信支付与银行动账通知，不读取聊天内容'),
            value: _config.enabled,
            onChanged: (v) => _updateConfig(_config.copyWith(enabled: v)),
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('监听微信支付与收款通知'),
            value: _config.captureWechat,
            onChanged: _config.enabled
                ? (v) => _updateConfig(_config.copyWith(captureWechat: v))
                : null,
          ),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('监听国内银行 App 与动账短信通知'),
            value: _config.captureBank,
            onChanged: _config.enabled
                ? (v) => _updateConfig(_config.copyWith(captureBank: v))
                : null,
          ),
          const SizedBox(height: SureSpacing.sm),
          SureButton(
            label: _syncingQueue ? '正在同步离线队列...' : '立即同步待处理通知队列',
            variant: SureButtonVariant.secondary,
            onPressed: _syncQueueNow,
            loading: _syncingQueue,
            fullWidth: true,
          ),
        ],
      ),
    );
  }

  Widget _buildShareGuideCard(
    BuildContext context,
    ThemeData theme,
  ) {
    final palette = SureColors.of(context).palette;
    return SureCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SureIcon(
                SureIcons.upload,
                size: SureIconSize.md,
                color: palette.textPrimary,
              ),
              const SizedBox(width: SureSpacing.md),
              Text(
                '系统「分享到记账工具」一键导入',
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.sm),
          Text(
            '1. 在微信或银行 App 导出 CSV / XLSX 账单文件；\n'
            '2. 点击「用其他应用打开」或系统「分享」并选择 Sure 记账；\n'
            '3. App 将直接打开入账前查重预览页，确认即可入账，无需连接电脑。',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildSimulatorCard(
    BuildContext context,
    ThemeData theme,
  ) {
    final palette = SureColors.of(context).palette;
    return SureCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '通知解析试测（纯本机离线）',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: SureSpacing.sm),
          TextField(
            controller: _sampleController,
            maxLines: 2,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '粘贴一条微信支付或银行动账通知文本',
              isDense: true,
            ),
          ),
          const SizedBox(height: SureSpacing.md),
          Row(
            children: [
              Expanded(
                child: SureButton(
                  label: '试解析',
                  variant: SureButtonVariant.secondary,
                  onPressed: () => _simulateParseAndIngest(commit: false),
                ),
              ),
              const SizedBox(width: SureSpacing.md),
              Expanded(
                child: SureButton(
                  label: '解析并入账',
                  onPressed: () => _simulateParseAndIngest(commit: true),
                  loading: _simulating,
                ),
              ),
            ],
          ),
          if (_previewParsed != null) ...[
            const SizedBox(height: SureSpacing.md),
            Container(
              padding: const EdgeInsets.all(SureSpacing.md),
              decoration: BoxDecoration(
                color: palette.surfaceInset,
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Text(
                '来源：${_previewParsed!.source} · 账户：${_previewParsed!.accountName}\n'
                '商户：${_previewParsed!.displayName} · 金额：${LocalMoneyFormat.signed(_previewParsed!.amountCents, expense: _previewParsed!.nature == 'expense')}',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentSection(
    BuildContext context,
    ThemeData theme,
  ) {
    final palette = SureColors.of(context).palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '最近自动捕获流水（${_recentCaptured.length}）',
          style: theme.textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: SureSpacing.md),
        if (_recentCaptured.isEmpty)
          SureCard(
            elevated: false,
            child: Text(
              '暂无通知自动捕获记录。开启通知监听或使用上方试测工具即可体验。',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          )
        else
          SureListGroup(
            children: [
              for (final tx in _recentCaptured)
                SureListRow(
                  title: tx.name,
                  subtitle:
                      '${tx.date} · ${tx.categoryName ?? '未分类'} · ${tx.source == 'wechat_notify' ? '微信通知' : '银行通知'}',
                  trailing: Text(
                    LocalMoneyFormat.signed(
                      tx.amountCents ?? 0,
                      expense: tx.nature == 'expense',
                    ),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: tx.nature == 'expense'
                          ? palette.textPrimary
                          : palette.success,
                    ),
                  ),
                  showChevron: true,
                  onTap: () async {
                    final changed = await showLocalTransactionDetailSheet(
                      context,
                      transaction: tx,
                      importService: _importService,
                    );
                    if (changed == true) {
                      await _loadState();
                    }
                  },
                ),
            ],
          ),
      ],
    );
  }
}
