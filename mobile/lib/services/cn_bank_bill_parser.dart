import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:chinese_codec/chinese_codec.dart';
import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';

import '../models/wechat_bill_models.dart';
import '../utils/wechat_amount_utils.dart';
import 'merchant_normalizer.dart';
import 'wechat_xlsx_reader.dart';

class CnBankParseResult {
  final String bankCode;
  final String bankName;
  final String? cardLast4;
  final String accountId;
  final String accountName;
  final WechatParseResult parsed;

  const CnBankParseResult({
    required this.bankCode,
    required this.bankName,
    this.cardLast4,
    required this.accountId,
    required this.accountName,
    required this.parsed,
  });
}

class _BankHeaderMapping {
  final int headerRowIndex;
  final int dateCol;
  final int? timeCol;
  final int? expenseCol;
  final int? incomeCol;
  final int? singleAmountCol;
  final int? directionCol;
  final int? counterpartyCol;
  final int? summaryCol;
  final int? refIdCol;
  final int? balanceCol;
  final int? notesCol;

  const _BankHeaderMapping({
    required this.headerRowIndex,
    required this.dateCol,
    this.timeCol,
    this.expenseCol,
    this.incomeCol,
    this.singleAmountCol,
    this.directionCol,
    this.counterpartyCol,
    this.summaryCol,
    this.refIdCol,
    this.balanceCol,
    this.notesCol,
  });
}

class _DecodedBankCsv {
  final String text;
  final String encoding;

  const _DecodedBankCsv({required this.text, required this.encoding});
}

/// Pure Dart parser for mainstream Chinese bank statements (CSV / XLSX).
///
/// Supports UTF-8 (with/without BOM), GB18030/GBK, and OOXML XLSX; handles both
/// dual-column (支出/收入 or 借方/贷方) and single-column signed/flagged amounts;
/// generates stable composite `external_id` fingerprints when a bank export
/// omits a reference number column while preserving distinct same-day same-amount
/// transactions.
class CnBankBillParser {
  CnBankBillParser._();

  static const int maxFileBytes = 50 * 1024 * 1024;
  static const int maxHeaderScanRows = 80;

  static const Map<String, (String code, String name)> _bankDetectors = {
    '招商银行': ('cmb', '招商银行'),
    '招行': ('cmb', '招商银行'),
    'cmb': ('cmb', '招商银行'),
    '工商银行': ('icbc', '工商银行'),
    '工行': ('icbc', '工商银行'),
    'icbc': ('icbc', '工商银行'),
    '建设银行': ('ccb', '建设银行'),
    '建行': ('ccb', '建设银行'),
    'ccb': ('ccb', '建设银行'),
    '农业银行': ('abc', '农业银行'),
    '农行': ('abc', '农业银行'),
    'abc': ('abc', '农业银行'),
    '中国银行': ('boc', '中国银行'),
    '中行': ('boc', '中国银行'),
    'boc': ('boc', '中国银行'),
    '交通银行': ('comm', '交通银行'),
    '交行': ('comm', '交通银行'),
    '邮储银行': ('psbc', '邮储银行'),
    '邮政储蓄': ('psbc', '邮储银行'),
    '中信银行': ('citic', '中信银行'),
    '光大银行': ('ceb', '光大银行'),
    '平安银行': ('pingan', '平安银行'),
    '浦发银行': ('spdb', '浦发银行'),
    '兴业银行': ('cib', '兴业银行'),
    '民生银行': ('cmbc', '民生银行'),
    '广发银行': ('cgb', '广发银行'),
  };

  static const List<String> _internalTransferKeywords = [
    '零钱充值',
    '零钱提现',
    '微信零钱提现',
    '财付通提现',
    '信用卡还款',
    '自动还款',
    '本人账户互转',
    '跨行转入本人',
    '活期转定期',
    '定期转活期',
    '理财申购',
    '理财赎回',
    '朝朝宝',
    '余额宝转入',
    '余额宝转出',
  ];

  static const List<String> _refundKeywords = [
    '退款',
    '退货',
    '冲正',
    '退回',
    '消费撤销',
  ];

  static final RegExp _scientificNotationRegex =
      RegExp(r'[eE][+-]?\d+|\.\d+$');
  static final RegExp _allDigitsLongRegex = RegExp(r'^\d{20,}$');
  static final RegExp _trailingTenZerosRegex = RegExp(r'0{10,}$');
  static final RegExp _excelSerialRegex = RegExp(r'^\d{5}(?:\.\d+)?$');
  static final RegExp _cardTailRegex =
      RegExp(r'(?:卡号|账号|银行卡|尾号|Account)[^\d\n]{0,12}(?:\d{4,15}|\*{2,})(\d{4})');

  static Future<CnBankParseResult> parseBankBill({
    required Uint8List bytes,
    required String fileName,
  }) {
    return Isolate.run(
      () => parseBankBillSync(bytes: bytes, fileName: fileName),
    );
  }

  static CnBankParseResult parseBankBillSync({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.length < 16) {
      throw const WechatParseException(
        WechatParseErrorCode.emptyFile,
        '银行账单文件内容为空或过小，请确认选择的是完整账单文件',
      );
    }
    if (bytes.length > maxFileBytes) {
      throw const WechatParseException(
        WechatParseErrorCode.fileTooLarge,
        '账单文件超过 50 MB 上限，请按月或季度分批导出后导入',
      );
    }

    final fileSha256 = sha256.convert(bytes).toString();

    if (_isZipMagic(bytes)) {
      final sheetRows = WechatXlsxReader.readFirstSheet(bytes);
      return _parseRows(
        sheetRows: sheetRows,
        fileName: fileName,
        fileType: 'xlsx',
        fileEncoding: 'xlsx-utf8',
        fileSha256: fileSha256,
      );
    }

    if (_isOle2Magic(bytes)) {
      throw const WechatParseException(
        WechatParseErrorCode.legacyXlsNotSupported,
        '暂不支持旧版 .xls 格式，请在银行 App/网银选择导出 CSV 或 XLSX',
      );
    }

    final decoded = _decodeCsvWithProbe(bytes);
    final csvRows = _parseCsvRowsWithLineNumbers(decoded.text);
    return _parseRows(
      sheetRows: csvRows,
      fileName: fileName,
      fileType: 'csv',
      fileEncoding: decoded.encoding,
      fileSha256: fileSha256,
    );
  }

  static bool _isZipMagic(Uint8List bytes) =>
      bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04;

  static bool _isOle2Magic(Uint8List bytes) =>
      bytes.length >= 8 &&
      bytes[0] == 0xD0 &&
      bytes[1] == 0xCF &&
      bytes[2] == 0x11 &&
      bytes[3] == 0xE0 &&
      bytes[4] == 0xA1 &&
      bytes[5] == 0xB1 &&
      bytes[6] == 0x1A &&
      bytes[7] == 0xE1;

  static _DecodedBankCsv _decodeCsvWithProbe(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      final text = utf8.decode(bytes.sublist(3), allowMalformed: false);
      return _DecodedBankCsv(text: text, encoding: 'utf-8-bom');
    }

    String? utf8Candidate;
    try {
      final candidate = utf8.decode(bytes, allowMalformed: false);
      final probeRows = _parseCsvRowsWithLineNumbers(candidate);
      if (_locateHeader(probeRows) != null) {
        return _DecodedBankCsv(text: candidate, encoding: 'utf-8');
      }
      utf8Candidate = candidate;
    } on FormatException {
      // Fall through to GB18030.
    }

    try {
      final gbText = gb18030.decode(bytes);
      final probeRows = _parseCsvRowsWithLineNumbers(gbText);
      if (_locateHeader(probeRows) != null) {
        return _DecodedBankCsv(text: gbText, encoding: 'gb18030');
      }
      throw const WechatParseException(
        WechatParseErrorCode.headerNotFound,
        '未识别到银行账单表头（需包含交易日期与支出/收入或交易金额列），请确认选择的是银行流水 CSV/XLSX',
      );
    } on FormatException {
      if (utf8Candidate != null) {
        throw const WechatParseException(
          WechatParseErrorCode.headerNotFound,
          '未识别到银行账单表头（需包含交易日期与支出/收入或交易金额列）',
        );
      }
      throw const WechatParseException(
        WechatParseErrorCode.unsupportedEncoding,
        '不支持的文件编码，请导出 UTF-8 或 GBK/GB18030 银行流水文件',
      );
    }
  }

  static List<WechatSheetRow> _parseCsvRowsWithLineNumbers(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    const converter = CsvToListConverter(
      eol: '\n',
      shouldParseNumbers: false,
      allowInvalid: true,
    );
    final parsed = converter.convert(normalized);
    final result = <WechatSheetRow>[];
    var line = 1;
    for (final rawRow in parsed) {
      final cells = rawRow.map((c) => c == null ? '' : c.toString()).toList(growable: false);
      result.add(WechatSheetRow(rowNumber: line, cells: cells));
      var extra = 0;
      for (final c in cells) {
        for (var i = 0; i < c.length; i++) {
          if (c.codeUnitAt(i) == 0x0A) extra++;
        }
      }
      line += 1 + extra;
    }
    return result;
  }

  static _BankHeaderMapping? _locateHeader(List<WechatSheetRow> rows) {
    final scanLimit =
        rows.length < maxHeaderScanRows ? rows.length : maxHeaderScanRows;
    for (var i = 0; i < scanLimit; i++) {
      final cells = rows[i].cells;
      int? dateCol;
      int? timeCol;
      int? expenseCol;
      int? incomeCol;
      int? singleAmountCol;
      int? directionCol;
      int? counterpartyCol;
      int? summaryCol;
      int? refIdCol;
      int? balanceCol;
      int? notesCol;

      for (var c = 0; c < cells.length; c++) {
        final key = _normHeader(cells[c]);
        if (key.isEmpty) continue;

        if (_matchesAny(key, const [
          '交易日期',
          '记账日期',
          '交易时间',
          '发生日期',
          '日期',
        ])) {
          dateCol ??= c;
        } else if (_matchesAny(key, const ['交易时刻', '时间'])) {
          timeCol ??= c;
        } else if (_matchesAny(key, const [
          '支出',
          '支出金额',
          '支出(元)',
          '借方发生额',
          '借方金额',
          '出账金额',
          '扣款金额',
        ])) {
          expenseCol ??= c;
        } else if (_matchesAny(key, const [
          '收入',
          '收入金额',
          '收入(元)',
          '贷方发生额',
          '贷方金额',
          '入账金额',
          '存入金额',
        ])) {
          incomeCol ??= c;
        } else if (_matchesAny(key, const [
          '交易金额',
          '发生额',
          '记账金额',
          '交易金额(元)',
          '金额',
          '金额(元)',
        ])) {
          singleAmountCol ??= c;
        } else if (_matchesAny(key, const [
          '借贷标志',
          '收支方向',
          '交易方向',
          '收/支',
          '借/贷',
        ])) {
          directionCol ??= c;
        } else if (_matchesAny(key, const [
          '对方户名',
          '对方账户名称',
          '交易对方',
          '商户名称',
          '收付款人',
          '对手方',
        ])) {
          counterpartyCol ??= c;
        } else if (_matchesAny(key, const [
          '摘要',
          '交易摘要',
          '交易类型',
          '业务摘要',
          '交易说明',
          '用途',
        ])) {
          summaryCol ??= c;
        } else if (_matchesAny(key, const [
          '流水号',
          '交易流水号',
          '核心流水号',
          '凭证号',
          '参考号',
          '主交易流水号',
          '交易单号',
        ])) {
          refIdCol ??= c;
        } else if (_matchesAny(key, const ['账户余额', '联机余额', '本次余额', '余额'])) {
          balanceCol ??= c;
        } else if (_matchesAny(key, const ['备注', '附言', '交易附言'])) {
          notesCol ??= c;
        }
      }

      // Guard: reject WeChat official headers so auto-detection never confuses WeChat for Bank.
      final joined = cells.map(_normHeader).join('|');
      if (joined.contains('交易单号') &&
          joined.contains('商户单号') &&
          joined.contains('支付方式') &&
          joined.contains('当前状态')) {
        return null;
      }

      final hasDualAmounts = expenseCol != null && incomeCol != null;
      final hasSingleAmount = singleAmountCol != null;
      if (dateCol != null && (hasDualAmounts || hasSingleAmount)) {
        return _BankHeaderMapping(
          headerRowIndex: i,
          dateCol: dateCol,
          timeCol: timeCol,
          expenseCol: expenseCol,
          incomeCol: incomeCol,
          singleAmountCol: singleAmountCol,
          directionCol: directionCol,
          counterpartyCol: counterpartyCol,
          summaryCol: summaryCol,
          refIdCol: refIdCol,
          balanceCol: balanceCol,
          notesCol: notesCol,
        );
      }
    }
    return null;
  }

  static CnBankParseResult _parseRows({
    required List<WechatSheetRow> sheetRows,
    required String fileName,
    required String fileType,
    required String fileEncoding,
    required String fileSha256,
  }) {
    final header = _locateHeader(sheetRows);
    if (header == null) {
      throw const WechatParseException(
        WechatParseErrorCode.headerNotFound,
        '未识别到国内银行账单表头（需包含交易日期及支出/收入或交易金额列）',
      );
    }

    // Detect bank identity & optional card last 4 digits from preamble + filename.
    final preambleBuffer = StringBuffer()..writeln(fileName);
    for (var i = 0; i < header.headerRowIndex; i++) {
      preambleBuffer.writeln(sheetRows[i].cells.join(' '));
    }
    final preambleText = preambleBuffer.toString();
    final (bankCode, bankName) = _detectBank(preambleText);
    final cardLast4 = _cardTailRegex.firstMatch(preambleText)?.group(1);
    final accountId = cardLast4 != null
        ? 'local_bank_${bankCode}_$cardLast4'
        : 'local_bank_$bankCode';
    final accountName = cardLast4 != null ? '$bankName($cardLast4)' : bankName;

    final parsedRows = <WechatParsedRow>[];
    final zeroRows = <WechatParsedRow>[];
    final errorItems = <WechatPreviewItem>[];
    final fingerprintCounts = <String, int>{};
    var totalDataRows = 0;

    for (var i = header.headerRowIndex + 1; i < sheetRows.length; i++) {
      final row = sheetRows[i];
      if (_shouldSkipNonDataRow(row.cells)) continue;
      totalDataRows++;

      final rawSummary = row.cells
          .map((c) => c.trim())
          .where((c) => c.isNotEmpty)
          .take(6)
          .join(' | ');
      final rawDate = _cellAt(row.cells, header.dateCol);
      final rawTime = _cellAt(row.cells, header.timeCol);
      final occurredAt = _parseBankDateTime(
        rawDate,
        rawTime,
        preferExcelSerial: row.numericColumns.contains(header.dateCol),
      );
      if (occurredAt == null) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '交易日期格式无法识别：「${rawDate.trim()}」',
            source: 'bank',
          ),
        );
        continue;
      }

      final amountResolution = _resolveBankAmount(row.cells, header);
      if (amountResolution == null) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '交易金额或借贷方向无法识别',
            source: 'bank',
          ),
        );
        continue;
      }

      final amountCents = amountResolution.amountCents;
      final nature = amountResolution.nature;
      final counterparty = _nullableText(_cellAt(row.cells, header.counterpartyCol));
      final summary = _nullableText(_cellAt(row.cells, header.summaryCol));
      final notes = _nullableText(_cellAt(row.cells, header.notesCol));
      final balance = _nullableText(_cellAt(row.cells, header.balanceCol));
      final rawRefId = _cellAt(row.cells, header.refIdCol);

      final occurredAtIso = _formatIsoDateTime(occurredAt);
      final dateStr = _formatIsoDate(occurredAt);

      // Resolve external_id (bank reference number or deterministic composite fingerprint).
      String externalId;
      final cleanedRef = _cleanRefId(rawRefId);
      if (cleanedRef.isCorrupted) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '银行流水号已出现科学计数法或末尾截断，请使用银行原始导出文件重新导入',
            source: 'bank',
          ),
        );
        continue;
      }
      if (cleanedRef.id != null) {
        externalId = cleanedRef.id!;
      } else {
        final baseKey =
            '$bankCode|$occurredAtIso|$nature|$amountCents|${counterparty ?? ''}|${summary ?? ''}|${balance ?? ''}';
        final dupSeq = (fingerprintCounts[baseKey] ?? 0) + 1;
        fingerprintCounts[baseKey] = dupSeq;
        final hash = sha256
            .convert(utf8.encode('$baseKey#$dupSeq'))
            .toString()
            .substring(0, 20);
        externalId = 'bank_${bankCode}_$hash';
      }

      final combinedText =
          '${counterparty ?? ''} ${summary ?? ''} ${notes ?? ''}'.trim();
      final normalizedMerchant = MerchantNormalizer.normalize(
        counterparty ?? summary,
      );
      final displayName = counterparty ?? summary ?? '$accountName流水';

      if (amountCents == 0) {
        zeroRows.add(
          WechatParsedRow(
            rowNumber: row.rowNumber,
            rawLineSummary: rawSummary,
            occurredAt: occurredAt,
            occurredAtIso: occurredAtIso,
            date: dateStr,
            rawType: summary,
            rawCounterparty: counterparty,
            normalizedMerchant: normalizedMerchant,
            displayName: displayName,
            productDesc: summary,
            rawDirection: nature == 'income' ? '收入' : '支出',
            amountCents: 0,
            amountDisplay: '0.00',
            amountDecimal: '0.00',
            paymentMethod: accountName,
            rawStatus: '已入账',
            externalId: externalId,
            notes: notes,
            nature: nature,
            kind: 'standard',
            excluded: false,
            isRefund: false,
            isInternalTransfer: false,
          ),
        );
        continue;
      }

      final isInternalTransfer = _internalTransferKeywords.any(combinedText.contains);
      final isCreditCardRepay =
          combinedText.contains('信用卡还款') || combinedText.contains('自动还款');
      final isRefund = !isInternalTransfer &&
          nature == 'income' &&
          _refundKeywords.any(combinedText.contains);

      final kind = isCreditCardRepay
          ? 'cc_payment'
          : (isInternalTransfer ? 'funds_movement' : 'standard');

      parsedRows.add(
        WechatParsedRow(
          rowNumber: row.rowNumber,
          rawLineSummary: rawSummary,
          occurredAt: occurredAt,
          occurredAtIso: occurredAtIso,
          date: dateStr,
          rawType: summary,
          rawCounterparty: counterparty,
          normalizedMerchant: normalizedMerchant,
          displayName: displayName,
          productDesc: summary,
          rawDirection: isInternalTransfer
              ? '不计收支'
              : (nature == 'income' ? '收入' : '支出'),
          amountCents: amountCents,
          amountDisplay: WechatAmountUtils.formatCentsPlain(amountCents),
          amountDecimal: WechatAmountUtils.formatAmountDecimal(
            cents: amountCents,
            nature: nature,
          ),
          paymentMethod: accountName,
          rawStatus: isRefund ? '退款入账' : '已入账',
          externalId: externalId,
          notes: notes,
          nature: nature,
          kind: kind,
          excluded: isInternalTransfer,
          isRefund: isRefund,
          isInternalTransfer: isInternalTransfer,
        ),
      );
    }

    return CnBankParseResult(
      bankCode: bankCode,
      bankName: bankName,
      cardLast4: cardLast4,
      accountId: accountId,
      accountName: accountName,
      parsed: WechatParseResult(
        fileName: fileName,
        fileType: fileType,
        fileEncoding: fileEncoding,
        fileSha256: fileSha256,
        currency: 'CNY',
        totalRows: totalDataRows,
        rows: parsedRows,
        zeroRows: zeroRows,
        skippedInTransitItems: const [],
        errorItems: errorItems,
      ),
    );
  }

  static (String, String) _detectBank(String text) {
    final lower = text.toLowerCase();
    for (final entry in _bankDetectors.entries) {
      if (lower.contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }
    return ('generic', '国内银行卡');
  }

  static _BankAmountResolution? _resolveBankAmount(
    List<String> cells,
    _BankHeaderMapping header,
  ) {
    if (header.expenseCol != null && header.incomeCol != null) {
      final rawExp = _cellAt(cells, header.expenseCol).trim();
      final rawInc = _cellAt(cells, header.incomeCol).trim();
      final expCents = _parseUnsignedBankAmount(rawExp);
      final incCents = _parseUnsignedBankAmount(rawInc);

      if (expCents != null && expCents > 0 && (incCents == null || incCents == 0)) {
        return _BankAmountResolution(amountCents: expCents, nature: 'expense');
      }
      if (incCents != null && incCents > 0 && (expCents == null || expCents == 0)) {
        return _BankAmountResolution(amountCents: incCents, nature: 'income');
      }
      if ((expCents == 0 || expCents == null) && (incCents == 0 || incCents == null)) {
        if (expCents == 0 || incCents == 0) {
          return const _BankAmountResolution(amountCents: 0, nature: 'expense');
        }
      }
      return null;
    }

    final rawSingle = _cellAt(cells, header.singleAmountCol).trim();
    if (rawSingle.isEmpty || rawSingle == '/' || rawSingle == '--') {
      return null;
    }
    final isNeg = rawSingle.startsWith('-') ||
        rawSingle.contains('−') ||
        (rawSingle.startsWith('(') && rawSingle.endsWith(')'));
    final isPos = rawSingle.startsWith('+');
    final cents = WechatAmountUtils.parseLegacyBackfillCents(rawSingle);
    if (cents == null) return null;

    final rawDir = _cellAt(cells, header.directionCol).trim();
    String? nature;
    if (rawDir.isNotEmpty) {
      if (rawDir == '借' ||
          rawDir == '支' ||
          rawDir == '支出' ||
          rawDir == '出' ||
          rawDir.toUpperCase() == 'D' ||
          rawDir.toUpperCase() == 'DR') {
        nature = 'expense';
      } else if (rawDir == '贷' ||
          rawDir == '收' ||
          rawDir == '收入' ||
          rawDir == '入' ||
          rawDir.toUpperCase() == 'C' ||
          rawDir.toUpperCase() == 'CR') {
        nature = 'income';
      }
    }
    nature ??= isNeg
        ? 'expense'
        : (isPos ? 'income' : 'income');

    return _BankAmountResolution(amountCents: cents, nature: nature);
  }

  static int? _parseUnsignedBankAmount(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed == '/' || trimmed == '--' || trimmed == '-') {
      return null;
    }
    return WechatAmountUtils.parseLegacyBackfillCents(trimmed);
  }

  static DateTime? _parseBankDateTime(
    String rawDate,
    String rawTime, {
    required bool preferExcelSerial,
  }) {
    final d = rawDate.replaceAll('\uFEFF', '').trim();
    if (d.isEmpty) return null;

    if ((preferExcelSerial || _excelSerialRegex.hasMatch(d)) &&
        _excelSerialRegex.hasMatch(d)) {
      final serial = double.tryParse(d);
      if (serial != null && serial >= 30000 && serial <= 80000) {
        final days = serial.floor();
        final seconds = ((serial - days) * 86400).round();
        return DateTime(1899, 12, 30).add(Duration(days: days, seconds: seconds));
      }
    }

    var dateNorm = d.replaceAll('/', '-').replaceAll('.', '-');
    // Compact YYYYMMDD -> YYYY-MM-DD
    final compact = RegExp(r'^(\d{4})(\d{2})(\d{2})(?:\s+(.*))?$').firstMatch(dateNorm);
    if (compact != null) {
      final tail = compact.group(4);
      dateNorm =
          '${compact.group(1)}-${compact.group(2)}-${compact.group(3)}${tail != null ? ' $tail' : ''}';
    }

    // Attach separate time column if date column has no time component.
    final t = rawTime.trim();
    if (!dateNorm.contains(':') && t.isNotEmpty) {
      final compactTime = RegExp(r'^(\d{2})(\d{2})(\d{2})$').firstMatch(t);
      final normalizedTime = compactTime != null
          ? '${compactTime.group(1)}:${compactTime.group(2)}:${compactTime.group(3)}'
          : t;
      dateNorm = '$dateNorm $normalizedTime';
    }

    final match = RegExp(
      r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T\s](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?$',
    ).firstMatch(dateNorm);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final hour = match.group(4) != null ? int.parse(match.group(4)!) : 0;
    final minute = match.group(5) != null ? int.parse(match.group(5)!) : 0;
    final second = match.group(6) != null ? int.parse(match.group(6)!) : 0;
    if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 59) {
      return null;
    }
    final dt = DateTime(year, month, day, hour, minute, second);
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }

  static ({String? id, bool isCorrupted}) _cleanRefId(String raw) {
    var text = raw.replaceAll('\u200B', '').replaceAll('\uFEFF', '').trim();
    if (text.startsWith('=')) text = text.substring(1).trim();
    if ((text.startsWith('"') && text.endsWith('"')) ||
        (text.startsWith("'") && text.endsWith("'"))) {
      if (text.length >= 2) text = text.substring(1, text.length - 1).trim();
    }
    text = text.replaceAll('\t', '').trim();
    if (text.isEmpty || text == '/' || text == '--') {
      return (id: null, isCorrupted: false);
    }
    if (_scientificNotationRegex.hasMatch(text) ||
        (_allDigitsLongRegex.hasMatch(text) && _trailingTenZerosRegex.hasMatch(text))) {
      return (id: null, isCorrupted: true);
    }
    return (id: text, isCorrupted: false);
  }

  static bool _shouldSkipNonDataRow(List<String> cells) {
    final nonEmpty =
        cells.map((c) => c.trim()).where((c) => c.isNotEmpty).toList();
    if (nonEmpty.isEmpty) return true;
    final first = nonEmpty.first;
    if (first.startsWith('---') || first.startsWith('===')) return true;
    if (nonEmpty.length <= 2 &&
        (first.startsWith('合计') ||
            first.startsWith('总计') ||
            first.startsWith('笔数') ||
            first.startsWith('注：') ||
            first.startsWith('注:') ||
            first.startsWith('说明') ||
            first.startsWith('打印') ||
            first.startsWith('导出'))) {
      return true;
    }
    return false;
  }

  static String _normHeader(String raw) {
    return raw
        .replaceAll('\uFEFF', '')
        .replaceAll('\u200B', '')
        .replaceAll('\u3000', ' ')
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
  }

  static bool _matchesAny(String value, List<String> candidates) =>
      candidates.contains(value);

  static String _cellAt(List<String> cells, int? index) {
    if (index == null || index < 0 || index >= cells.length) return '';
    return cells[index];
  }

  static String? _nullableText(String raw) {
    final trimmed = raw.replaceAll('\u200B', '').replaceAll('\uFEFF', '').trim();
    if (trimmed.isEmpty || trimmed == '/' || trimmed == '--') return null;
    return trimmed;
  }

  static String _formatIsoDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}'
        'T${two(dt.hour)}:${two(dt.minute)}:${two(dt.second)}';
  }

  static String _formatIsoDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year.toString().padLeft(4, '0')}-${two(dt.month)}-${two(dt.day)}';
  }
}

class _BankAmountResolution {
  final int amountCents;
  final String nature;

  const _BankAmountResolution({
    required this.amountCents,
    required this.nature,
  });
}
