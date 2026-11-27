import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/import_batch.dart';
import '../models/wechat_bill_models.dart';
import '../services/ai_assist_config_service.dart';
import '../services/cn_bank_import_service.dart';
import '../services/database_helper.dart';
import '../services/log_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../widgets/ai_assist_status_badge.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_list_group.dart';
import 'ai_assist_entry.dart';
import 'wechat_import_preview_screen.dart';

/// Picked bill file, kept as raw bytes so no temporary path has to be retained.
class PickedBillFile {
  const PickedBillFile({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Injectable file source so widget tests never touch the platform channel.
typedef BillFilePicker = Future<PickedBillFile?> Function();

/// Page 2 — WeChat bill import: pick a CSV/XLSX, review the dry-run preview,
/// then commit. Also lists past batches with per-batch revert.
class WechatImportScreen extends StatefulWidget {
  const WechatImportScreen({
    super.key,
    this.importService,
    this.filePicker,
    this.accountId = DatabaseHelper.defaultWechatAccountId,
    this.showAppBar = true,
  });

  final WechatImportService? importService;
  final BillFilePicker? filePicker;
  final String accountId;

  /// False when hosted by the local shell, which already draws the top bar.
  final bool showAppBar;

  @override
  State<WechatImportScreen> createState() => WechatImportScreenState();
}

/// Public so the local shell can refresh the AI status card when the user
/// toggles AI from another tab (the shell keeps all three tabs alive in an
/// IndexedStack, so nothing rebuilds on its own).
class WechatImportScreenState extends State<WechatImportScreen> {
  late final WechatImportService _service;
  late final CnBankImportService _bankService;
  late final BillFilePicker _pickFile;

  List<ImportBatch> _batches = const [];
  bool _loadingBatches = true;
  bool _batchesFailed = false;
  bool _parsing = false;
  bool _parsingBank = false;
  bool _guideExpanded = true;
  String? _revertingBatchId;
  AiAssistConfig _aiConfig = const AiAssistConfig();

  @override
  void initState() {
    super.initState();
    _service = widget.importService ?? WechatImportService();
    _bankService = CnBankImportService();
    _pickFile = widget.filePicker ?? _defaultFilePicker;
    _loadBatches();
    unawaited(_loadAiConfig());
  }

  static Future<PickedBillFile?> _defaultFilePicker() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
      withData: true,
    );
    final file = result?.files.singleOrNull;
    if (file == null) return null;
    final bytes = file.bytes;
    if (bytes == null) return null;
    return PickedBillFile(bytes: bytes, name: file.name);
  }

  /// Re-reads the AI config so the status card is not stale after the user
  /// changes it on the "More" tab.
  Future<void> reloadAiState() => _loadAiConfig();

  Future<void> _loadAiConfig() async {
    final config = await AiAssistConfigService.instance.loadConfig();
    if (!mounted) return;
    setState(() => _aiConfig = config);
  }

  Future<void> _loadBatches() async {
    setState(() {
      _loadingBatches = true;
      _batchesFailed = false;
    });
    try {
      final batches = await _service.getImportBatches();
      if (!mounted) return;
      setState(() {
        _batches = batches;
        _loadingBatches = false;
        // A user with history already knows how to export; start collapsed.
        _guideExpanded = batches.isEmpty;
      });
    } catch (e) {
      LogService.instance.warning(
        'WechatImport',
        'Failed to load import batches with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() {
        _loadingBatches = false;
        _batchesFailed = true;
      });
    }
  }

  Future<void> _selectFile() async {
    if (_parsing) return;
    setState(() => _parsing = true);
    try {
      final picked = await _pickFile();
      if (picked == null || !mounted) return;
      final preview = await _service.buildPreview(
        bytes: picked.bytes,
        fileName: picked.name,
        accountId: widget.accountId,
      );
      if (!mounted) return;
      final committed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => WechatImportPreviewScreen(
            preview: preview,
            importService: _service,
          ),
        ),
      );
      if (committed == true) {
        await _loadBatches();
      }
    } on WechatParseException catch (e) {
      if (!mounted) return;
      _showError(_parseErrorMessage(e.code));
    } catch (e) {
      LogService.instance.warning(
        'WechatImport',
        'Preview failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      _showError(AppLocalizations.of(context).wechatImportErrorGeneric);
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  Future<void> _selectBankFile() async {
    if (_parsingBank || _parsing) return;
    setState(() => _parsingBank = true);
    try {
      final picked = await _pickFile();
      if (picked == null || !mounted) return;
      final preview = await _bankService.buildPreview(
        bytes: picked.bytes,
        fileName: picked.name,
      );
      if (!mounted) return;
      final committed = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => WechatImportPreviewScreen(
            preview: preview,
            importService: _service,
            bankImportService: _bankService,
          ),
        ),
      );
      if (committed == true) {
        await _loadBatches();
      }
    } on WechatParseException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    } catch (e) {
      LogService.instance.warning(
        'CnBankImport',
        'Bank preview failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      _showError(AppLocalizations.of(context).wechatImportErrorGeneric);
    } finally {
      if (mounted) setState(() => _parsingBank = false);
    }
  }

  String _parseErrorMessage(WechatParseErrorCode code) {
    final l = AppLocalizations.of(context);
    switch (code) {
      case WechatParseErrorCode.headerNotFound:
      case WechatParseErrorCode.emptyFile:
      case WechatParseErrorCode.invalidXlsx:
      case WechatParseErrorCode.unsupportedEncoding:
        return l.wechatImportErrorHeaderNotFound;
      case WechatParseErrorCode.legacyXlsNotSupported:
      case WechatParseErrorCode.encryptedFileNotSupported:
        return l.wechatImportErrorLegacyXls;
      case WechatParseErrorCode.fileTooLarge:
        return l.wechatImportErrorGeneric;
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: SureColors.of(context).palette.destructive,
      ),
    );
  }

  Future<void> _revert(ImportBatch batch) async {
    final l = AppLocalizations.of(context);
    setState(() => _revertingBatchId = batch.id);
    try {
      final modified = await _service.countModifiedInBatch(batch.id);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => _RevertDialog(
          insertedCount: batch.insertedCount,
          modifiedCount: modified,
        ),
      );
      if (confirmed != true || !mounted) return;
      final result = await _service.revertImportBatch(batch.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.wechatImportBatchRevertDone(result.deletedCount)),
        ),
      );
      await _loadBatches();
    } catch (e) {
      LogService.instance.warning(
        'WechatImport',
        'Revert failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.wechatImportBatchRevertFailed),
          backgroundColor: SureColors.of(context).palette.destructive,
        ),
      );
    } finally {
      if (mounted) setState(() => _revertingBatchId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: widget.showAppBar
          ? AppBar(title: Text(l.wechatImportTitle))
          : null,
      body: RefreshIndicator(
        onRefresh: _loadBatches,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            SureSpacing.xl,
            SureSpacing.md,
            SureSpacing.xl,
            listBottomPadding(context),
          ),
          children: [
            _buildPickerCard(context),
            const SizedBox(height: SureSpacing.lg),
            _buildBankPickerCard(context),
            const SizedBox(height: SureSpacing.lg),
            _buildReceiptScanCard(context),
            const SizedBox(height: SureSpacing.xl),
            _buildGuideCard(context),
            const SizedBox(height: SureSpacing.xl),
            _buildHistory(context),
          ],
        ),
      ),
    );
  }

  Widget _buildPickerCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.wechatImportPickerTitle,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: SureSpacing.sm),
          Text(
            l.wechatImportSelectFileHint,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.lg),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: SureSpacing.lg,
              vertical: SureSpacing.md,
            ),
            decoration: BoxDecoration(
              color: palette.containerInset,
              borderRadius: BorderRadius.circular(SureTokens.radiusMd),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.wechatImportTargetAccount,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
                Text(
                  DatabaseHelper.defaultWechatAccountName,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: SureTokens.weightMedium),
                ),
              ],
            ),
          ),
          const SizedBox(height: SureSpacing.xl),
          SureButton(
            label: _parsing
                ? l.wechatImportParsing
                : l.wechatImportSelectFileButton,
            onPressed: _selectFile,
            size: SureButtonSize.lg,
            fullWidth: true,
            loading: _parsing,
            leading: const SureIcon(
              SureIcons.fileSpreadsheet,
              size: SureIconSize.md,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBankPickerCard(BuildContext context) {
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '导入国内银行卡账单（自动跨源去重）',
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: SureSpacing.xs),
          Text(
            '支持招行、工行、建行、农行、中行、交行、邮储等 CSV/XLSX（UTF-8 / GB18030），微信绑卡消费自动与微信账单去重、本人互转自动排除。',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureButton(
            label: _parsingBank ? '正在解析银行账单...' : '选择银行卡账单文件',
            variant: SureButtonVariant.secondary,
            onPressed: _selectBankFile,
            loading: _parsingBank,
            fullWidth: true,
            leading: const SureIcon(
              SureIcons.fileSpreadsheet,
              size: SureIconSize.md,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptScanCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      elevated: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  l.aiImportCardTitle,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: SureTokens.weightSemibold),
                ),
              ),
              const SizedBox(width: SureSpacing.sm),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: AiAssistStatusBadge(config: _aiConfig),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.xs),
          Text(
            l.aiImportCardSubtitle,
            style:
                theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureButton(
            label: l.aiImportCardButton,
            variant: SureButtonVariant.secondary,
            onPressed: _openReceiptScan,
            fullWidth: true,
            leading: const SureIcon(SureIcons.camera, size: SureIconSize.md),
          ),
        ],
      ),
    );
  }

  Future<void> _openReceiptScan() async {
    await openAiReceiptScan(context);
    if (!mounted) return;
    await _loadAiConfig();
  }

  Widget _buildGuideCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      elevated: false,
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: SureSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _guideExpanded = !_guideExpanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: SureSpacing.sm),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l.wechatImportGuideTitle,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(fontWeight: SureTokens.weightMedium),
                    ),
                  ),
                  SureIcon(
                    _guideExpanded
                        ? SureIcons.chevronUp
                        : SureIcons.chevronDown,
                    size: SureIconSize.md,
                    color: palette.textSubdued,
                  ),
                ],
              ),
            ),
          ),
          if (_guideExpanded)
            Padding(
              padding: const EdgeInsets.only(bottom: SureSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _guideStep(context, l.wechatImportGuideStep1),
                  _guideStep(context, l.wechatImportGuideStep2),
                  _guideStep(context, l.wechatImportGuideStep3),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _guideStep(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: SureSpacing.xs),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: SureColors.of(context).palette.textSecondary,
            ),
      ),
    );
  }

  Widget _buildHistory(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;

    if (_loadingBatches) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: SureSpacing.huge),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_batchesFailed) {
      return SureCard(
        child: Column(
          children: [
            SureIcon(
              SureIcons.circleAlert,
              size: SureIconSize.xxl,
              color: palette.destructive,
            ),
            const SizedBox(height: SureSpacing.lg),
            Text(
              l.wechatImportErrorGeneric,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: SureSpacing.lg),
            SureButton(
              label: l.commonTryAgain,
              onPressed: _loadBatches,
              leading: const SureIcon(SureIcons.refresh, size: SureIconSize.sm),
            ),
          ],
        ),
      );
    }

    if (_batches.isEmpty) {
      return SureCard(
        child: Column(
          children: [
            SureIcon(
              SureIcons.receipt,
              size: SureIconSize.xxl,
              color: palette.textSubdued,
            ),
            const SizedBox(height: SureSpacing.lg),
            Text(
              l.wechatImportHistoryEmpty,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: SureSpacing.sm),
            Text(
              l.wechatImportHistoryEmptySubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          ],
        ),
      );
    }

    return SureListGroup(
      header: l.wechatImportHistoryHeader,
      children: [
        for (final batch in _batches) _buildBatchRow(context, batch),
      ],
    );
  }

  Widget _buildBatchRow(BuildContext context, ImportBatch batch) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final reverted = batch.isReverted;
    final reverting = _revertingBatchId == batch.id;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: SureSpacing.xl,
        vertical: 14,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: SureIcon(
              SureIcons.fileSpreadsheet,
              size: SureIconSize.md,
              color: palette.textSubdued,
            ),
          ),
          const SizedBox(width: SureSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  batch.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: SureTokens.weightMedium),
                ),
                const SizedBox(height: 2),
                Text(
                  '${LocalMoneyFormat.shortDateTime(context, batch.createdAt.toIso8601String())} · '
                  '${l.wechatImportBatchSummary(batch.insertedCount, batch.skippedDuplicateCount + batch.skippedZeroCount, batch.refundCount)}',
                  maxLines: 2,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  reverted ? l.wechatImportBatchReverted : '',
                  style: theme.textTheme.labelSmall
                      ?.copyWith(color: palette.textSubdued),
                ),
              ],
            ),
          ),
          const SizedBox(width: SureSpacing.sm),
          if (!reverted && batch.insertedCount > 0)
            SureButton(
              label: l.wechatImportBatchRevert,
              onPressed: reverting ? null : () => _revert(batch),
              variant: SureButtonVariant.outline,
              size: SureButtonSize.sm,
              loading: reverting,
              leading: const SureIcon(
                SureIcons.rotateCcw,
                size: SureIconSize.sm,
              ),
            ),
        ],
      ),
    );
  }
}

class _RevertDialog extends StatelessWidget {
  const _RevertDialog({
    required this.insertedCount,
    required this.modifiedCount,
  });

  final int insertedCount;
  final int modifiedCount;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final body = modifiedCount > 0
        ? l.wechatImportBatchRevertConfirmWithModified(
            insertedCount,
            modifiedCount,
          )
        : l.wechatImportBatchRevertConfirm(insertedCount);

    return AlertDialog(
      title: Text(l.wechatImportBatchRevertTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(body),
          if (modifiedCount > 0) ...[
            const SizedBox(height: SureSpacing.lg),
            Container(
              padding: const EdgeInsets.all(SureSpacing.md),
              decoration: BoxDecoration(
                color: palette.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Text(
                l.wechatImportBatchRevertModifiedWarning(modifiedCount),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: palette.warning),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(l.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(foregroundColor: palette.destructive),
          child: Text(l.wechatImportBatchRevertAction),
        ),
      ],
    );
  }
}
