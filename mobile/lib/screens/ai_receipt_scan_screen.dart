import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/ai_assist_models.dart';
import '../models/local_category.dart';
import '../providers/privacy_provider.dart';
import '../services/ai_assist_config_service.dart';
import '../services/ai_receipt_scanner_service.dart';
import '../services/log_service.dart';
import '../services/wechat_import_service.dart';
import '../theme/sure_colors.dart';
import '../theme/sure_spacing.dart';
import '../theme/sure_tokens.dart';
import '../utils/list_bottom_padding.dart';
import '../utils/local_money_format.dart';
import '../utils/money_masker.dart';
import '../utils/transaction_source_label.dart';
import '../utils/wechat_amount_utils.dart';
import '../widgets/ai_category_picker_sheet.dart';
import '../widgets/money_text.dart';
import '../widgets/sure_button.dart';
import '../widgets/sure_card.dart';
import '../widgets/sure_icon.dart';
import '../widgets/sure_segmented_control.dart';
import '../widgets/sure_text_field.dart';

/// A picked receipt image, kept as raw bytes so nothing has to survive on disk.
class PickedReceiptImage {
  const PickedReceiptImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;

  double get megabytes => bytes.length / (1024 * 1024);
}

/// Injectable image source so widget tests never touch a platform channel.
typedef ReceiptImagePicker = Future<PickedReceiptImage?> Function();

/// Page — single-image receipt/screenshot scan against the user's own vision
/// model, with a fully editable draft, local duplicate detection and no upload
/// of anything except the image the user picked.
class AiReceiptScanScreen extends StatefulWidget {
  const AiReceiptScanScreen({
    super.key,
    this.scannerService,
    this.configService,
    this.importService,
    this.imagePicker,
    this.allowDuplicates = false,
  });

  final AiReceiptScannerService? scannerService;
  final AiAssistConfigService? configService;
  final WechatImportService? importService;
  final ReceiptImagePicker? imagePicker;

  /// Test seam: skip the duplicate confirmation dialog.
  final bool allowDuplicates;

  @override
  State<AiReceiptScanScreen> createState() => _AiReceiptScanScreenState();
}

class _AiReceiptScanScreenState extends State<AiReceiptScanScreen> {
  late final AiReceiptScannerService _scanner;
  late final AiAssistConfigService _configService;
  late final WechatImportService _importService;

  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _productController = TextEditingController();
  final _timeController = TextEditingController();

  List<LocalCategory> _categories = const [];
  AiAssistConfig _config = const AiAssistConfig();
  PickedReceiptImage? _picked;
  AiReceiptDraft? _draft;
  DateTime _draftTime = DateTime.now();
  String _draftDirection = 'expense';
  String? _selectedCategoryId;
  String? _selectedCategoryName;

  /// Which picker produced the current image, so "重选" reopens the same one
  /// (a file rejected for size can only be replaced via the file picker).
  bool _lastFromFiles = false;
  bool _rememberMerchant = true;

  bool _parsing = false;
  bool _committing = false;
  // A rejected pick keeps its preview but never offers "analyze": the file is
  // already known to be unusable, so the button would only fail again.
  bool _pickRejected = false;
  String? _error;
  String? _amountError;

  @override
  void initState() {
    super.initState();
    _scanner = widget.scannerService ?? AiReceiptScannerService();
    _configService = widget.configService ?? AiAssistConfigService.instance;
    _importService = widget.importService ?? WechatImportService();
    unawaited(_load());
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _productController.dispose();
    _timeController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final config = await _configService.loadConfig();
    final categories = await _importService.getLocalCategories();
    if (!mounted) return;
    setState(() {
      _config = config;
      _categories = categories;
    });
  }

  Future<PickedReceiptImage?> _pick({required bool fromFiles}) async {
    final injected = widget.imagePicker;
    if (injected != null) return injected();
    final result = await FilePicker.pickFiles(
      type: fromFiles ? FileType.custom : FileType.image,
      allowedExtensions: fromFiles ? const ['png', 'jpg', 'jpeg', 'webp'] : null,
      withData: true,
    );
    final file = result?.files.singleOrNull;
    final bytes = file?.bytes;
    if (file == null || bytes == null) return null;
    return PickedReceiptImage(bytes: bytes, name: file.name);
  }

  Future<void> _selectImage({required bool fromFiles}) async {
    if (_parsing) return;
    _lastFromFiles = fromFiles;
    final picked = await _pick(fromFiles: fromFiles);
    if (picked == null || !mounted) return;

    // Local gate: format + size are checked before any network request, so an
    // oversized or unsupported file never reaches the model endpoint.
    final validation = _scanner.validateImageBytes(picked.bytes, picked.name);
    if (!validation.valid) {
      final l = AppLocalizations.of(context);
      // Localized here rather than echoing the engine's message so the size case
      // reports the actual file size the user picked.
      final message = validation.byteLength > AiReceiptScannerService.maxImageBytes
          ? l.aiScanSizeExceeded('${picked.megabytes.toStringAsFixed(1)} MB')
          : (validation.errorMessage ?? l.aiScanParseFailed);
      setState(() {
        _picked = picked;
        _draft = null;
        _pickRejected = true;
        _error = message;
      });
      return;
    }
    setState(() {
      _picked = picked;
      _draft = null;
      _pickRejected = false;
      _error = null;
    });
  }

  Future<void> _parse() async {
    final picked = _picked;
    if (picked == null || _parsing) return;
    setState(() {
      _parsing = true;
      _error = null;
    });
    try {
      final draft = await _scanner.analyzeReceiptImage(
        bytes: picked.bytes,
        fileName: picked.name,
      );
      if (!mounted) return;
      setState(() {
        _draft = draft;
        _draftTime = draft.occurredAt;
        _draftDirection = draft.direction == 'income' ? 'income' : 'expense';
        _amountController.text =
            WechatAmountUtils.formatCentsPlain(draft.amountCents);
        _merchantController.text = draft.merchantName;
        _productController.text = draft.productDesc;
        _selectedCategoryId = draft.suggestedCategoryId;
        _selectedCategoryName = draft.suggestedCategoryName;
        _rememberMerchant = true;
        _amountError = null;
        _syncTimeField();
      });
    } on AiAssistException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      LogService.instance.warning(
        'AiReceiptScan',
        'Receipt analysis failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(
        () => _error = AppLocalizations.of(context).aiScanParseFailed,
      );
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
  }

  int? _parsedCents() =>
      WechatAmountUtils.parseWechatAmountCents(_amountController.text.trim());

  Future<void> _pickTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _draftTime,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_draftTime),
    );
    if (!mounted) return;
    setState(() {
      _draftTime = DateTime(
        date.year,
        date.month,
        date.day,
        time?.hour ?? _draftTime.hour,
        time?.minute ?? _draftTime.minute,
      );
      _syncTimeField();
    });
  }

  void _syncTimeField() {
    _timeController.text = LocalMoneyFormat.fullDateTime(
      context,
      _draftTime.toIso8601String(),
    );
  }

  Future<void> _pickCategory() async {
    final picked = await showAiCategoryPickerSheet(
      context,
      categories: _categories,
      direction: _draftDirection,
      selectedId: _selectedCategoryId,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedCategoryId = picked.id;
      _selectedCategoryName = picked.name;
    });
  }

  Future<void> _commit({bool allowDuplicate = false}) async {
    final draft = _draft;
    if (draft == null || _committing) return;
    final cents = _parsedCents();
    if (cents == null || cents <= 0) {
      setState(
        () => _amountError = AppLocalizations.of(context).aiScanAmountInvalid,
      );
      return;
    }
    final merchant = _merchantController.text.trim();
    final updatedDraft = draft.copyWith(
      occurredAt: _draftTime,
      direction: _draftDirection,
      amountCents: cents,
      merchantName: merchant,
      productDesc: _productController.text.trim(),
      suggestedCategoryId: _selectedCategoryId ?? draft.suggestedCategoryId,
      suggestedCategoryName:
          _selectedCategoryName ?? draft.suggestedCategoryName,
    );

    setState(() {
      _committing = true;
      _amountError = null;
      _error = null;
    });

    // The lock covers the write only. The duplicate dialog must run after it is
    // released: choosing "仍作为新消费入账" re-enters _commit, which returns
    // immediately while _committing is still true (that silent return was the
    // P0 — the forced write never happened).
    AiReceiptCommitResult? result;
    try {
      result = await _scanner.commitReceiptDraft(
        draft: updatedDraft,
        rememberMerchant: _rememberMerchant && merchant.isNotEmpty,
        allowDuplicate: allowDuplicate || widget.allowDuplicates,
      );
    } on AiAssistException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      return;
    } catch (e) {
      LogService.instance.warning(
        'AiReceiptScan',
        'Committing receipt failed with ${e.runtimeType}',
      );
      if (!mounted) return;
      setState(() => _error = AppLocalizations.of(context).aiScanCommitFailed);
      return;
    } finally {
      if (mounted) setState(() => _committing = false);
    }

    if (!mounted) return;
    if (result.isDuplicateConflict) {
      final choice = await _showDuplicateDialog(result);
      if (choice == 'force' && mounted) {
        await _commit(allowDuplicate: true);
      }
      return;
    }

    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l.aiScanCommitDone(
            result.transaction?.name ?? merchant,
            LocalMoneyFormat.byNature(cents, _draftDirection),
          ),
        ),
      ),
    );
    Navigator.pop(context, true);
  }

  /// Shows the same-amount/same-day conflict and returns the user's choice
  /// (`'force'`, `'skip'` or null when dismissed). The caller re-enters _commit
  /// for `'force'` after its own lock is released.
  Future<String?> _showDuplicateDialog(AiReceiptCommitResult result) async {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final candidate = result.duplicateCandidates.isEmpty
        ? null
        : result.duplicateCandidates.first;
    final cents = _parsedCents() ?? 0;

    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.aiScanDuplicateTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (candidate != null)
              Text(
                _existingRecordLine(l, candidate, cents),
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: palette.textSecondary),
              ),
            const SizedBox(height: SureSpacing.sm),
            Text(
              l.aiScanDraftRecord(
                LocalMoneyFormat.fullDate(context, _draftTime),
                _merchantController.text.trim(),
                LocalMoneyFormat.byNature(cents, _draftDirection),
              ),
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: palette.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'force'),
            child: Text(l.aiScanDuplicateForce),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'skip'),
            child: Text(l.aiScanDuplicateSkip),
          ),
        ],
      ),
    );
    if (!mounted) return null;
    return choice;
  }

  /// The existing-record line of the duplicate card. It names the source so a
  /// user can tell a re-imported WeChat row apart from the bank side of the
  /// same WeChat card payment — both are same-day, same-amount expenses.
  String _existingRecordLine(
    AppLocalizations l,
    AiReceiptDuplicateCandidate candidate,
    int cents,
  ) {
    final amount = LocalMoneyFormat.byNature(
      candidate.amountCents,
      _draftDirection,
    );
    final source = transactionSourceLabel(l, candidate.source);
    if (source == null) {
      return l.aiScanExistingRecord(candidate.date, candidate.name, amount);
    }
    return l.aiScanExistingRecordSource(
      source,
      candidate.date,
      candidate.name,
      amount,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final draft = _draft;
    final canCommit = draft != null && !_committing && !_parsing;

    return Scaffold(
      appBar: AppBar(title: Text(l.aiScanTitle)),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                SureSpacing.xl,
                SureSpacing.md,
                SureSpacing.xl,
                // The confirm bar below carries the inset inside its own
                // SafeArea; without it the list must clear the navigation bar.
                canCommit ? SureSpacing.huge : listBottomPadding(context),
              ),
              children: [
                _buildPrivacyCard(context),
                const SizedBox(height: SureSpacing.lg),
                _buildPickerCard(context),
                if (_parsing) ...[
                  const SizedBox(height: SureSpacing.xl),
                  _buildParsingCard(context),
                ],
                if (draft != null) ...[
                  const SizedBox(height: SureSpacing.xl),
                  _buildDraftCard(context, draft),
                ],
                if (_error != null) ...[
                  const SizedBox(height: SureSpacing.lg),
                  _buildErrorBanner(context, _error!),
                ],
              ],
            ),
          ),
          if (canCommit)
            Container(
              decoration: BoxDecoration(
                color: palette.container,
                border: Border(top: BorderSide(color: palette.borderSecondary)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(SureSpacing.xl),
                  child: SureButton(
                    label: l.aiScanConfirmCommit,
                    fullWidth: true,
                    loading: _committing,
                    onPressed: _commit,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPrivacyCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final model = _config.effectiveVisionModel;
    return SureCard(
      elevated: false,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SureIcon(
            SureIcons.shieldCheck,
            size: SureIconSize.md,
            color: palette.success,
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.aiScanPrivacyTitle,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: SureTokens.weightSemibold),
                ),
                if (model.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    l.aiScanCurrentModel(model),
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ],
                const SizedBox(height: SureSpacing.xs),
                Text(
                  l.aiScanPrivacyBody,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPickerCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final picked = _picked;
    final draft = _draft;

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (picked == null) ...[
            Center(
              child: SureIcon(
                SureIcons.image,
                size: SureIconSize.xxl,
                color: palette.textSubdued,
              ),
            ),
            const SizedBox(height: SureSpacing.md),
            Text(
              l.aiScanPickHint,
              textAlign: TextAlign.center,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: palette.textSecondary),
            ),
            const SizedBox(height: SureSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: SureButton(
                    label: l.aiScanPickFromGallery,
                    variant: SureButtonVariant.outline,
                    leading: SureIcon(
                      SureIcons.camera,
                      size: SureIconSize.sm,
                      color: palette.textPrimary,
                    ),
                    onPressed: () => _selectImage(fromFiles: false),
                  ),
                ),
                const SizedBox(width: SureSpacing.md),
                Expanded(
                  child: SureButton(
                    label: l.aiScanPickFromFiles,
                    variant: SureButtonVariant.outline,
                    leading: SureIcon(
                      SureIcons.upload,
                      size: SureIconSize.sm,
                      color: palette.textPrimary,
                    ),
                    onPressed: () => _selectImage(fromFiles: true),
                  ),
                ),
              ],
            ),
          ] else ...[
            InkWell(
              onTap: () => _showFullImage(context, picked),
              child: Container(
                constraints: const BoxConstraints(maxHeight: 180),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: palette.surfaceInset,
                  borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.memory(
                  picked.bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => Center(
                    child: SureIcon(
                      SureIcons.image,
                      size: SureIconSize.xl,
                      color: palette.textSubdued,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: SureSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${picked.name} · ${picked.megabytes.toStringAsFixed(1)} MB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: palette.textSecondary),
                  ),
                ),
                TextButton(
                  onPressed: _parsing
                      ? null
                      : () => _selectImage(fromFiles: _lastFromFiles),
                  child: Text(l.aiScanReselect),
                ),
              ],
            ),
            if (!_pickRejected) ...[
              const SizedBox(height: SureSpacing.md),
              SureButton(
                label: draft == null ? l.aiScanStartParse : l.aiScanReparse,
                fullWidth: true,
                loading: _parsing,
                onPressed: _parsing ? null : _parse,
                leading:
                    const SureIcon(SureIcons.sparkles, size: SureIconSize.md),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _showFullImage(BuildContext context, PickedReceiptImage picked) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(SureSpacing.xl),
        child: GestureDetector(
          onTap: () => Navigator.pop(ctx),
          child: InteractiveViewer(
            maxScale: 4,
            child: Image.memory(picked.bytes, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Widget _buildParsingCard(BuildContext context) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: SureSpacing.md),
              Expanded(
                child: Text(
                  l.aiScanParsing,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: palette.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: SureSpacing.lg),
          for (final width in <double>[double.infinity, 180])
            Padding(
              padding: const EdgeInsets.only(bottom: SureSpacing.sm),
              child: Container(
                height: 12,
                width: width,
                decoration: BoxDecoration(
                  color: palette.surfaceInset,
                  borderRadius: BorderRadius.circular(SureTokens.radiusMd),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDraftCard(BuildContext context, AiReceiptDraft draft) {
    final l = AppLocalizations.of(context);
    final palette = SureColors.of(context).palette;
    final theme = Theme.of(context);
    final hidden = context.watch<PrivacyProvider>().hidden;
    final cents = _parsedCents();
    final merchantEmpty = _merchantController.text.trim().isEmpty;

    return SureCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.aiScanDraftTitle,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: SureTokens.weightSemibold),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureSegmentedControl<String>(
            selected: _draftDirection,
            onChanged: (value) => setState(() {
              if (value == _draftDirection) return;
              _draftDirection = value;
              // The old direction's category cannot apply to the new one, and
              // _commit falls back to draft.suggestedCategoryId when nothing is
              // selected — that would silently file a switched-direction entry
              // under the category of the direction the user just left. Seed
              // the neutral bucket for the new direction instead.
              final expense = value == 'expense';
              _selectedCategoryId = expense
                  ? LocalCategory.otherExpenseCategoryId
                  : LocalCategory.otherIncomeCategoryId;
              _selectedCategoryName = expense
                  ? LocalCategory.otherExpenseCategoryName
                  : LocalCategory.otherIncomeCategoryName;
            }),
            segments: [
              SureSegment(value: 'expense', label: l.aiScanDirectionExpense),
              SureSegment(value: 'income', label: l.aiScanDirectionIncome),
            ],
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _amountController,
            label: l.aiScanAmountLabel,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            helperText: _amountError ??
                (cents == null
                    ? null
                    : MoneyMasker.mask(
                        LocalMoneyFormat.plain(cents),
                        hidden: hidden,
                      )),
            onChanged: (_) => setState(() => _amountError = null),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            label: l.aiScanTimeLabel,
            readOnly: true,
            controller: _timeController,
            suffixIcon: SureIcon(
              SureIcons.chevronDown,
              size: SureIconSize.md,
              color: palette.textSecondary,
            ),
            onTap: _pickTime,
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _merchantController,
            label: l.aiScanMerchantLabel,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: SureSpacing.lg),
          SureTextField(
            controller: _productController,
            label: l.aiScanProductLabel,
          ),
          const SizedBox(height: SureSpacing.lg),
          InkWell(
            onTap: _pickCategory,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: SureSpacing.xl,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: palette.container,
                borderRadius: BorderRadius.circular(SureTokens.radiusLg),
                border: Border.all(color: palette.borderSecondary),
              ),
              child: Row(
                children: [
                  SureIcon(
                    SureIcons.tag,
                    size: SureIconSize.sm,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: Text(
                      _selectedCategoryName ?? l.aiScanCategoryLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: palette.textPrimary),
                    ),
                  ),
                  SureIcon(
                    SureIcons.chevronDown,
                    size: SureIconSize.md,
                    color: palette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (draft.reason.isNotEmpty) ...[
            const SizedBox(height: SureSpacing.md),
            Container(
              padding: const EdgeInsets.all(SureSpacing.md),
              decoration: BoxDecoration(
                color: palette.containerInset,
                borderRadius: BorderRadius.circular(SureTokens.radiusMd),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SureIcon(
                    SureIcons.sparkles,
                    size: SureIconSize.sm,
                    color: palette.info,
                  ),
                  const SizedBox(width: SureSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.aiScanReasonTitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                            fontWeight: SureTokens.weightMedium,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          draft.reason,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: SureSpacing.md),
          Container(
            padding: const EdgeInsets.all(SureSpacing.md),
            decoration: BoxDecoration(
              color: palette.containerInset,
              borderRadius: BorderRadius.circular(SureTokens.radiusLg),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 32,
                  height: 32,
                  child: Checkbox(
                    value: _rememberMerchant && !merchantEmpty,
                    onChanged: merchantEmpty
                        ? null
                        : (value) =>
                            setState(() => _rememberMerchant = value ?? false),
                  ),
                ),
                const SizedBox(width: SureSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.txDetailRememberMerchant,
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(fontWeight: SureTokens.weightMedium),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        merchantEmpty
                            ? l.txDetailRememberUnavailable
                            : l.txDetailRememberMerchantHint(
                                _merchantController.text.trim(),
                                _selectedCategoryName ?? '',
                              ),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: palette.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (cents != null) ...[
            const SizedBox(height: SureSpacing.md),
            MoneyText(
              MoneyMasker.mask(
                LocalMoneyFormat.byNature(cents, _draftDirection),
                hidden: hidden,
              ),
              trend: _draftDirection == 'income'
                  ? MoneyTrend.inflow
                  : MoneyTrend.outflow,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.right,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, String message) {
    final palette = SureColors.of(context).palette;
    return Container(
      padding: const EdgeInsets.all(SureSpacing.lg),
      decoration: BoxDecoration(
        color: palette.destructive.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(SureTokens.radiusMd),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SureIcon(
            SureIcons.circleAlert,
            size: SureIconSize.sm,
            color: palette.destructive,
          ),
          const SizedBox(width: SureSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: palette.destructive),
            ),
          ),
        ],
      ),
    );
  }
}
