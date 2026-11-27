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

class _HeaderMapping {
  final int headerRowIndex;
  final int dateCol;
  final int counterpartyCol;
  final int directionCol;
  final int amountCol;
  final int externalIdCol;
  final int? typeCol;
  final int? productCol;
  final int? paymentMethodCol;
  final int? statusCol;
  final int? merchantOrderIdCol;
  final int? notesCol;

  const _HeaderMapping({
    required this.headerRowIndex,
    required this.dateCol,
    required this.counterpartyCol,
    required this.directionCol,
    required this.amountCol,
    required this.externalIdCol,
    this.typeCol,
    this.productCol,
    this.paymentMethodCol,
    this.statusCol,
    this.merchantOrderIdCol,
    this.notesCol,
  });
}

class _DecodedCsv {
  final String text;
  final String encoding;

  const _DecodedCsv({required this.text, required this.encoding});
}

/// Pure Dart WeChat Pay CSV/XLSX parser.
///
/// Runs cleanly inside `Isolate.run` without Flutter UI or SQLite dependencies.
class WechatBillParser {
  WechatBillParser._();

  static const int maxFileBytes = 50 * 1024 * 1024; // 50 MB
  static const int maxHeaderScanRows = 80;
  static const String reimportGuidanceText =
      '请回微信重新导出原始账单，勿用 Excel/WPS 打开保存后再次导入，已入账的正常记录会自动跳过';

  static const Set<String> _inTransitOrFailedStatuses = {
    '等待对方收钱',
    '待对方确认收款',
    '待确认',
    '支付失败',
    '交易关闭',
    '充值失败',
    '提现失败',
    '已撤销',
  };

  static const List<String> _insuranceExclusions = [
    '运费险退款保障服务',
    '退款保障服务',
    '退款险',
    '运费险',
    '退货险',
    '退运险',
    '退换无忧',
  ];

  static final RegExp _scientificNotationRegex =
      RegExp(r'[eE][+-]?\d+|\.\d+$');
  static final RegExp _allDigitsLongRegex = RegExp(r'^\d{20,}$');
  static final RegExp _trailingTenZerosRegex = RegExp(r'0{10,}$');
  static final RegExp _excelSerialRegex = RegExp(r'^\d{5}(?:\.\d+)?$');

  static Future<WechatParseResult> parseWechatBill({
    required Uint8List bytes,
    required String fileName,
  }) {
    return Isolate.run(
      () => parseWechatBillSync(bytes: bytes, fileName: fileName),
    );
  }

  static WechatParseResult parseWechatBillSync({
    required Uint8List bytes,
    required String fileName,
  }) {
    if (bytes.length < 16) {
      throw const WechatParseException(
        WechatParseErrorCode.emptyFile,
        '账单文件内容为空或过小，请确认选择的是微信导出的完整账单文件',
      );
    }
    if (bytes.length > maxFileBytes) {
      throw const WechatParseException(
        WechatParseErrorCode.fileTooLarge,
        '账单文件超过 50 MB 上限，请按月分批导出后再导入',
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
      if (_looksLikeEncryptedOle2Xlsx(bytes, fileName)) {
        throw const WechatParseException(
          WechatParseErrorCode.encryptedFileNotSupported,
          '该表格受密码保护，请先取消密码或使用微信导出的原始文件',
        );
      }
      throw const WechatParseException(
        WechatParseErrorCode.legacyXlsNotSupported,
        '暂不支持旧版 .xls 格式，请在微信账单下载页选择原始 CSV 或 XLSX',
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

  static bool _looksLikeEncryptedOle2Xlsx(Uint8List bytes, String fileName) {
    if (fileName.toLowerCase().endsWith('.xlsx')) {
      return true;
    }
    // Check UTF-16LE "EncryptedPackage" or "EncryptionInfo" inside OLE2 header/directory.
    final probeLimit = bytes.length < 16384 ? bytes.length : 16384;
    final asciiProbe = String.fromCharCodes(
      bytes.sublist(0, probeLimit).where((b) => b >= 32 && b <= 126),
    );
    return asciiProbe.contains('EncryptedPackage') ||
        asciiProbe.contains('EncryptionInfo');
  }

  static _DecodedCsv _decodeCsvWithProbe(Uint8List bytes) {
    // 1. BOM check: UTF-8 BOM, UTF-16LE, UTF-16BE.
    if (bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF) {
      try {
        final text = utf8.decode(bytes.sublist(3), allowMalformed: false);
        return _DecodedCsv(text: text, encoding: 'utf-8-bom');
      } on FormatException {
        throw const WechatParseException(
          WechatParseErrorCode.unsupportedEncoding,
          '文件包含 UTF-8 BOM 但正文字节已损坏，请重新从微信导出账单',
        );
      }
    }

    if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      return _DecodedCsv(
        text: _decodeUtf16(bytes.sublist(2), littleEndian: true),
        encoding: 'utf-16',
      );
    }

    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return _DecodedCsv(
        text: _decodeUtf16(bytes.sublist(2), littleEndian: false),
        encoding: 'utf-16',
      );
    }

    // 2. Strict UTF-8 probe (no BOM).
    String? utf8Candidate;
    try {
      final candidate = utf8.decode(bytes, allowMalformed: false);
      final checkLen = candidate.length < 4096 ? candidate.length : 4096;
      if (!candidate.substring(0, checkLen).contains('\uFFFD')) {
        utf8Candidate = candidate;
        final probeRows = _parseCsvRowsWithLineNumbers(candidate);
        if (_locateHeader(probeRows) != null) {
          return _DecodedCsv(text: candidate, encoding: 'utf-8');
        }
      }
    } on FormatException {
      // Fall through to GB18030 / GBK probe.
    }

    // 3. Strict GB18030 probe (fully covers GBK and GB2312).
    try {
      final gbText = gb18030.decode(bytes);
      final probeRows = _parseCsvRowsWithLineNumbers(gbText);
      if (_locateHeader(probeRows) != null) {
        return _DecodedCsv(text: gbText, encoding: 'gb18030');
      }
      throw const WechatParseException(
        WechatParseErrorCode.headerNotFound,
        '未识别到微信账单表头（需包含交易时间、交易对方、收/支、金额、交易单号），请确认文件未损坏或重新从微信导出',
      );
    } on FormatException {
      if (utf8Candidate != null) {
        throw const WechatParseException(
          WechatParseErrorCode.headerNotFound,
          '未识别到微信账单表头（需包含交易时间、交易对方、收/支、金额、交易单号），请确认文件未损坏或重新从微信导出',
        );
      }
      throw const WechatParseException(
        WechatParseErrorCode.unsupportedEncoding,
        '不支持的文件编码，请确认文件为微信导出的原始 UTF-8 或 GBK/GB18030 CSV',
      );
    }
  }

  static String _decodeUtf16(Uint8List bytes, {required bool littleEndian}) {
    if (bytes.length % 2 != 0) {
      throw const WechatParseException(
        WechatParseErrorCode.unsupportedEncoding,
        'UTF-16 账单文件字节长度异常，请重新导出',
      );
    }
    final codeUnits = Uint16List(bytes.length ~/ 2);
    for (var i = 0; i < codeUnits.length; i++) {
      final b0 = bytes[i * 2];
      final b1 = bytes[i * 2 + 1];
      codeUnits[i] = littleEndian ? (b0 | (b1 << 8)) : ((b0 << 8) | b1);
    }
    return String.fromCharCodes(codeUnits);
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
    var physicalLine = 1;
    for (final rawRow in parsed) {
      final cells = rawRow
          .map((cell) => cell == null ? '' : cell.toString())
          .toList(growable: false);
      result.add(WechatSheetRow(rowNumber: physicalLine, cells: cells));

      var extraLines = 0;
      for (final cell in cells) {
        for (var i = 0; i < cell.length; i++) {
          if (cell.codeUnitAt(i) == 0x0A) extraLines++;
        }
      }
      physicalLine += 1 + extraLines;
    }
    return result;
  }

  static _HeaderMapping? _locateHeader(List<WechatSheetRow> rows) {
    final scanLimit =
        rows.length < maxHeaderScanRows ? rows.length : maxHeaderScanRows;
    for (var i = 0; i < scanLimit; i++) {
      final cells = rows[i].cells;
      int? dateCol;
      int? counterpartyCol;
      int? directionCol;
      int? amountCol;
      int? externalIdCol;
      int? typeCol;
      int? productCol;
      int? paymentMethodCol;
      int? statusCol;
      int? merchantOrderIdCol;
      int? notesCol;

      for (var c = 0; c < cells.length; c++) {
        final key = _normalizeHeaderCell(cells[c]);
        if (key == '交易时间') {
          dateCol = c;
        } else if (key == '交易对方') {
          counterpartyCol = c;
        } else if (key == '收/支') {
          directionCol = c;
        } else if (key == '金额' || key == '金额(元)') {
          amountCol = c;
        } else if (key == '交易单号') {
          externalIdCol = c;
        } else if (key == '交易类型') {
          typeCol = c;
        } else if (key == '商品') {
          productCol = c;
        } else if (key == '支付方式') {
          paymentMethodCol = c;
        } else if (key == '当前状态') {
          statusCol = c;
        } else if (key == '商户单号') {
          merchantOrderIdCol = c;
        } else if (key == '备注') {
          notesCol = c;
        }
      }

      if (dateCol != null &&
          counterpartyCol != null &&
          directionCol != null &&
          amountCol != null &&
          externalIdCol != null) {
        return _HeaderMapping(
          headerRowIndex: i,
          dateCol: dateCol,
          counterpartyCol: counterpartyCol,
          directionCol: directionCol,
          amountCol: amountCol,
          externalIdCol: externalIdCol,
          typeCol: typeCol,
          productCol: productCol,
          paymentMethodCol: paymentMethodCol,
          statusCol: statusCol,
          merchantOrderIdCol: merchantOrderIdCol,
          notesCol: notesCol,
        );
      }
    }
    return null;
  }

  static String _normalizeHeaderCell(String raw) {
    return raw
        .replaceAll('\uFEFF', '')
        .replaceAll('\u200B', '')
        .replaceAll('\u200C', '')
        .replaceAll('\u200D', '')
        .replaceAll('\u3000', ' ')
        .replaceAll('（', '(')
        .replaceAll('）', ')')
        .replaceAll(RegExp(r'\s+'), '')
        .trim();
  }

  static WechatParseResult _parseRows({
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
        '未识别到微信账单表头（需包含交易时间、交易对方、收/支、金额、交易单号），请确认文件未损坏或重新从微信导出',
      );
    }

    final parsedRows = <WechatParsedRow>[];
    final zeroRows = <WechatParsedRow>[];
    final inTransitItems = <WechatPreviewItem>[];
    final errorItems = <WechatPreviewItem>[];
    var totalDataRows = 0;

    for (var i = header.headerRowIndex + 1; i < sheetRows.length; i++) {
      final row = sheetRows[i];
      if (_shouldSkipNonDataRow(row.cells)) {
        continue;
      }
      totalDataRows++;

      final rawSummary = _buildRawSummary(row.cells);
      final rawDate = _cellAt(row.cells, header.dateCol);
      final rawCounterparty = _cellAt(row.cells, header.counterpartyCol);
      final rawDirection = _cellAt(row.cells, header.directionCol);
      final rawAmount = _cellAt(row.cells, header.amountCol);
      final rawExternalId = _cellAt(row.cells, header.externalIdCol);
      final rawType = _nullableText(_cellAt(row.cells, header.typeCol));
      final productDesc = _nullableText(_cellAt(row.cells, header.productCol));
      final paymentMethod =
          _nullableText(_cellAt(row.cells, header.paymentMethodCol));
      final rawStatus = _nullableText(_cellAt(row.cells, header.statusCol));
      final rawMerchantOrderId = _cellAt(row.cells, header.merchantOrderIdCol);
      final notes = _nullableText(_cellAt(row.cells, header.notesCol));

      // 1. Validate & parse date.
      final occurredAt = _parseDateTime(
        rawDate,
        preferExcelSerial: row.numericColumns.contains(header.dateCol),
      );
      if (occurredAt == null) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '交易时间格式无法识别：「${rawDate.trim()}」',
          ),
        );
        continue;
      }

      // 2. Validate direction.
      final dir = rawDirection.trim();
      if (dir != '支出' &&
          dir != '收入' &&
          dir != '/' &&
          dir != '-' &&
          dir != '中性交易' &&
          dir != '不计收支') {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '收/支方向无法识别：「$dir」',
          ),
        );
        continue;
      }

      // 3. Validate amount (pure integer cents, non-negative).
      final amountCents = WechatAmountUtils.parseWechatAmountCents(rawAmount);
      if (amountCents == null) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '交易金额格式非法或为负数：「${rawAmount.trim()}」',
          ),
        );
        continue;
      }

      // 4. Validate external_id (28+ char string, guard scientific notation & >=10 trailing zeros).
      final idValidation = _validateExternalId(rawExternalId);
      if (idValidation.errorReason != null) {
        errorItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.error,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: idValidation.errorReason!,
            reimportGuidance: idValidation.guidance,
          ),
        );
        continue;
      }
      final externalId = idValidation.cleanedId!;

      // Clean merchant_order_id (optional).
      final merchantOrderId = _cleanOptionalOrderId(rawMerchantOrderId);

      // Clean counterparty & fallback displayName.
      final counterparty = _nullableText(rawCounterparty);
      final normalizedMerchant = MerchantNormalizer.normalize(counterparty);
      final displayName = counterparty ?? productDesc ?? rawType ?? '微信账单记录';

      final occurredAtIso = _formatIsoDateTime(occurredAt);
      final dateStr = _formatIsoDate(occurredAt);

      // 5. State machine Priority 1: In-transit / failed / closed (not actually paid).
      if (_isInTransitOrClosedStatus(rawStatus)) {
        inTransitItems.add(
          WechatPreviewItem(
            status: PreviewItemStatus.skippedInTransit,
            rowNumber: row.rowNumber,
            rawSummary: rawSummary,
            reason: '交易未实际扣款或已关闭（${rawStatus ?? ''}），不计入收支',
          ),
        );
        continue;
      }

      // 6. Zero-amount rows go to skippedZeroItems (neutral gray, never red error).
      if (amountCents == 0) {
        zeroRows.add(
          WechatParsedRow(
            rowNumber: row.rowNumber,
            rawLineSummary: rawSummary,
            occurredAt: occurredAt,
            occurredAtIso: occurredAtIso,
            date: dateStr,
            rawType: rawType,
            rawCounterparty: counterparty,
            normalizedMerchant: normalizedMerchant,
            displayName: displayName,
            productDesc: productDesc,
            rawDirection: dir,
            amountCents: 0,
            amountDisplay: '0.00',
            amountDecimal: '0.00',
            paymentMethod: paymentMethod,
            rawStatus: rawStatus,
            externalId: externalId,
            merchantOrderId: merchantOrderId,
            notes: notes,
            nature: dir == '收入' ? 'income' : 'expense',
            kind: 'standard',
            excluded: false,
            isRefund: false,
            isInternalTransfer: false,
          ),
        );
        continue;
      }

      // 7. State machine Priorities 2..6.
      final state = _resolveStateMachine(
        rawDirection: dir,
        rawType: rawType,
        rawCounterparty: counterparty,
        productDesc: productDesc,
        rawStatus: rawStatus,
      );

      final parsedRow = WechatParsedRow(
        rowNumber: row.rowNumber,
        rawLineSummary: rawSummary,
        occurredAt: occurredAt,
        occurredAtIso: occurredAtIso,
        date: dateStr,
        rawType: rawType,
        rawCounterparty: counterparty,
        normalizedMerchant: normalizedMerchant,
        displayName: displayName,
        productDesc: productDesc,
        rawDirection: dir,
        amountCents: amountCents,
        amountDisplay: WechatAmountUtils.formatCentsPlain(amountCents),
        amountDecimal: WechatAmountUtils.formatAmountDecimal(
          cents: amountCents,
          nature: state.nature,
        ),
        paymentMethod: paymentMethod,
        rawStatus: rawStatus,
        externalId: externalId,
        merchantOrderId: merchantOrderId,
        notes: notes,
        nature: state.nature,
        kind: state.kind,
        excluded: state.excluded,
        isRefund: state.isRefund,
        isInternalTransfer: state.isInternalTransfer,
      );
      parsedRows.add(parsedRow);
    }

    return WechatParseResult(
      fileName: fileName,
      fileType: fileType,
      fileEncoding: fileEncoding,
      fileSha256: fileSha256,
      currency: 'CNY',
      totalRows: totalDataRows,
      rows: parsedRows,
      zeroRows: zeroRows,
      skippedInTransitItems: inTransitItems,
      errorItems: errorItems,
    );
  }

  static bool _shouldSkipNonDataRow(List<String> cells) {
    final nonEmpty =
        cells.map((c) => c.trim()).where((c) => c.isNotEmpty).toList();
    if (nonEmpty.isEmpty) return true;
    final first = nonEmpty.first;
    if (first.startsWith('---') || first.startsWith('===')) {
      return true;
    }
    if (nonEmpty.length <= 2 &&
        (first.startsWith('注：') ||
            first.startsWith('注:') ||
            first.startsWith('说明：') ||
            first.startsWith('特别提示') ||
            first.startsWith('合计') ||
            first.startsWith('共 '))) {
      return true;
    }
    return false;
  }

  static String _cellAt(List<String> cells, int? index) {
    if (index == null || index < 0 || index >= cells.length) return '';
    return cells[index];
  }

  static String? _nullableText(String raw) {
    final trimmed = raw.replaceAll('\u200B', '').replaceAll('\uFEFF', '').trim();
    if (trimmed.isEmpty || trimmed == '/' || trimmed == '--') {
      return null;
    }
    return trimmed;
  }

  static String _buildRawSummary(List<String> cells) {
    final previewCells = cells
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .take(6)
        .join(' | ');
    return previewCells.length > 120
        ? '${previewCells.substring(0, 117)}...'
        : previewCells;
  }

  static String _stripOrderShell(String raw) {
    var text = raw.replaceAll('\u200B', '').replaceAll('\uFEFF', '').trim();
    // Unwrap Excel formula protection ="420000..." or = "..."
    for (var i = 0; i < 3; i++) {
      final before = text;
      if (text.startsWith('=')) {
        text = text.substring(1).trim();
      }
      if ((text.startsWith('"') && text.endsWith('"')) ||
          (text.startsWith("'") && text.endsWith("'"))) {
        if (text.length >= 2) {
          text = text.substring(1, text.length - 1).trim();
        }
      }
      text = text.replaceAll('""', '"').trim();
      if (text == before) break;
    }
    return text.replaceAll('\t', '').trim();
  }

  static _IdValidation _validateExternalId(String raw) {
    final cleaned = _stripOrderShell(raw);
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '--') {
      return const _IdValidation(
        errorReason: '缺失交易单号，无法确保幂等防重',
      );
    }

    if (_scientificNotationRegex.hasMatch(cleaned)) {
      return const _IdValidation(
        errorReason: '交易单号已变成科学计数法（精度丢失），无法防重入账',
        guidance: reimportGuidanceText,
      );
    }

    if (_allDigitsLongRegex.hasMatch(cleaned) &&
        _trailingTenZerosRegex.hasMatch(cleaned)) {
      return const _IdValidation(
        errorReason: '交易单号末尾连续 10 位以上为 0（疑似被 Excel 截断），已拦截防误并账',
        guidance: reimportGuidanceText,
      );
    }

    return _IdValidation(cleanedId: cleaned);
  }

  static String? _cleanOptionalOrderId(String raw) {
    final cleaned = _stripOrderShell(raw);
    if (cleaned.isEmpty || cleaned == '/' || cleaned == '--') {
      return null;
    }
    if (_scientificNotationRegex.hasMatch(cleaned)) {
      return null;
    }
    return cleaned;
  }

  static DateTime? _parseDateTime(
    String raw, {
    required bool preferExcelSerial,
  }) {
    final trimmed = raw.replaceAll('\uFEFF', '').trim();
    if (trimmed.isEmpty) return null;

    if ((preferExcelSerial || _excelSerialRegex.hasMatch(trimmed)) &&
        _excelSerialRegex.hasMatch(trimmed)) {
      final serial = double.tryParse(trimmed);
      if (serial != null && serial >= 30000 && serial <= 80000) {
        final days = serial.floor();
        final frac = serial - days;
        final seconds = (frac * 86400).round();
        return DateTime(1899, 12, 30).add(Duration(days: days, seconds: seconds));
      }
    }

    final normalized = trimmed.replaceAll('/', '-');
    // Match YYYY-MM-DD[ T]HH:mm(:ss)?
    final match = RegExp(
      r'^(\d{4})-(\d{1,2})-(\d{1,2})(?:[T\s](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?$',
    ).firstMatch(normalized);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final hour = match.group(4) != null ? int.parse(match.group(4)!) : 0;
    final minute = match.group(5) != null ? int.parse(match.group(5)!) : 0;
    final second = match.group(6) != null ? int.parse(match.group(6)!) : 0;

    if (month < 1 ||
        month > 12 ||
        day < 1 ||
        day > 31 ||
        hour > 23 ||
        minute > 59 ||
        second > 59) {
      return null;
    }

    final dt = DateTime(year, month, day, hour, minute, second);
    if (dt.year != year || dt.month != month || dt.day != day) {
      return null;
    }
    return dt;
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

  static bool _isInTransitOrClosedStatus(String? rawStatus) {
    if (rawStatus == null) return false;
    final status = rawStatus.trim();
    if (_inTransitOrFailedStatuses.contains(status)) {
      return true;
    }
    // Never intercept '已过期' or '已退还' or '已全额退款' / '已部分退款'.
    if (status.contains('已过期') ||
        status.contains('已退还') ||
        status.contains('退款')) {
      return false;
    }
    return status.contains('等待对方') ||
        status.contains('待对方确认') ||
        status.contains('支付失败') ||
        status.contains('交易关闭') ||
        status.contains('充值失败') ||
        status.contains('提现失败');
  }

  static bool _isNeutralDirection(String dir) =>
      dir == '/' || dir == '-' || dir == '中性交易' || dir == '不计收支';

  static bool _containsRefundTextWithoutInsurance(String? text) {
    if (text == null || text.isEmpty) return false;
    var cleaned = text;
    for (final exclusion in _insuranceExclusions) {
      cleaned = cleaned.replaceAll(exclusion, '');
    }
    return cleaned.contains('退款') || cleaned.contains('退回');
  }

  static _RowState _resolveStateMachine({
    required String rawDirection,
    required String? rawType,
    required String? rawCounterparty,
    required String? productDesc,
    required String? rawStatus,
  }) {
    // Priority 2: Credit card repayment
    if ((rawType ?? '').contains('信用卡还款') ||
        (rawCounterparty ?? '').contains('信用卡还款') ||
        (productDesc ?? '').contains('信用卡还款')) {
      return const _RowState(
        nature: 'expense',
        kind: 'cc_payment',
        excluded: true,
        isRefund: false,
        isInternalTransfer: true,
      );
    }

    // Priority 3: Refund / return offset
    final isRefundType = _containsRefundTextWithoutInsurance(rawType);
    final isRefundProduct = _containsRefundTextWithoutInsurance(productDesc);
    final statusStr = rawStatus ?? '';

    if (rawDirection == '收入') {
      final isRefundStatus = statusStr.contains('退款') ||
          statusStr.contains('退还') ||
          statusStr.contains('已撤回') ||
          statusStr.contains('已退回');
      if (isRefundType || isRefundStatus || isRefundProduct) {
        return const _RowState(
          nature: 'income',
          kind: 'standard',
          excluded: false,
          isRefund: true,
          isInternalTransfer: false,
        );
      }
    } else if (_isNeutralDirection(rawDirection)) {
      final isNeutralRefundStatus = statusStr.contains('已全额退款') ||
          statusStr.contains('已部分退款') ||
          statusStr.contains('退款成功') ||
          statusStr.contains('已退款') ||
          statusStr.contains('已退回') ||
          statusStr.contains('已退还');
      if (isRefundType || isNeutralRefundStatus || isRefundProduct) {
        return const _RowState(
          nature: 'income',
          kind: 'standard',
          excluded: false,
          isRefund: true,
          isInternalTransfer: false,
        );
      }

      // Priority 4: Internal funds movement (neutral)
      final combinedTransferText = '${rawType ?? ''} ${productDesc ?? ''}';
      final isOutflow = combinedTransferText.contains('提现') ||
          combinedTransferText.contains('转出');
      return _RowState(
        nature: isOutflow ? 'expense' : 'income',
        kind: 'funds_movement',
        excluded: true,
        isRefund: false,
        isInternalTransfer: true,
      );
    }

    // Priority 5: Real expense (including refunded/expired original expenses)
    if (rawDirection == '支出') {
      return const _RowState(
        nature: 'expense',
        kind: 'standard',
        excluded: false,
        isRefund: false,
        isInternalTransfer: false,
      );
    }

    // Priority 6: Real income
    return const _RowState(
      nature: 'income',
      kind: 'standard',
      excluded: false,
      isRefund: false,
      isInternalTransfer: false,
    );
  }
}

class _IdValidation {
  final String? cleanedId;
  final String? errorReason;
  final String? guidance;

  const _IdValidation({
    this.cleanedId,
    this.errorReason,
    this.guidance,
  });
}

class _RowState {
  final String nature;
  final String kind;
  final bool excluded;
  final bool isRefund;
  final bool isInternalTransfer;

  const _RowState({
    required this.nature,
    required this.kind,
    required this.excluded,
    required this.isRefund,
    required this.isInternalTransfer,
  });
}
