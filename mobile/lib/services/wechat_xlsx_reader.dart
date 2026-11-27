import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/wechat_bill_models.dart';

class WechatSheetRow {
  final int rowNumber;
  final List<String> cells;
  final Set<int> numericColumns;

  const WechatSheetRow({
    required this.rowNumber,
    required this.cells,
    this.numericColumns = const {},
  });
}

/// Low-level OOXML XLSX reader designed specifically to avoid floating-point
/// precision loss on 28+ digit WeChat transaction IDs and handle the three
/// standard OOXML traps:
/// 1) Dynamic first-sheet lookup via `xl/workbook.xml` + `xl/_rels/workbook.xml.rels`,
/// 2) Rich-text `<si>` / `<is>` recursive `<t>` concatenation skipping `<rPh>`,
/// 3) Sparse column positioning via `<c r="AB20">` coordinates.
class WechatXlsxReader {
  WechatXlsxReader._();

  static const int maxEntryXmlBytes = 100 * 1024 * 1024; // 100 MB
  static const int maxTotalXmlBytes = 150 * 1024 * 1024; // 150 MB

  static final RegExp _cellColRegex = RegExp(r'^([A-Za-z]+)');

  static List<WechatSheetRow> readFirstSheet(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw const WechatParseException(
        WechatParseErrorCode.invalidXlsx,
        '无法解压 XLSX 账单文件，请确认文件未损坏或重新从微信导出',
      );
    }

    final entriesByLowerPath = <String, ArchiveFile>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final normalized = _normalizeZipPath(file.name);
      entriesByLowerPath[normalized.toLowerCase()] = file;
    }

    if (entriesByLowerPath.containsKey('encryptioninfo') ||
        entriesByLowerPath.containsKey('encryptedpackage')) {
      throw const WechatParseException(
        WechatParseErrorCode.encryptedFileNotSupported,
        '该表格受密码保护，请先取消密码或使用微信导出的原始文件',
      );
    }

    var totalDecodedBytes = 0;

    Uint8List? readEntryBytes(String path) {
      final entry = entriesByLowerPath[_normalizeZipPath(path).toLowerCase()];
      if (entry == null) return null;
      if (entry.size > maxEntryXmlBytes) {
        throw const WechatParseException(
          WechatParseErrorCode.fileTooLarge,
          '账单文件解压后体积过大，超出安全限制',
        );
      }
      final data = entry.readBytes();
      if (data == null) return null;
      totalDecodedBytes += data.length;
      if (data.length > maxEntryXmlBytes ||
          totalDecodedBytes > maxTotalXmlBytes) {
        throw const WechatParseException(
          WechatParseErrorCode.fileTooLarge,
          '账单文件解压后体积过大，超出安全限制',
        );
      }
      return data;
    }

    // 1. Resolve first worksheet path dynamically via workbook.xml + rels.
    final sheetPath = _resolveFirstSheetPath(readEntryBytes);
    final sheetBytes = readEntryBytes(sheetPath);
    if (sheetBytes == null) {
      throw const WechatParseException(
        WechatParseErrorCode.invalidXlsx,
        'XLSX 文件中未找到账单工作表，请重新从微信导出原始账单',
      );
    }

    // 2. Parse sharedStrings.xml if present (with rich-text + <rPh> exclusion).
    final sharedStringsBytes = readEntryBytes('xl/sharedStrings.xml');
    final sharedStrings = sharedStringsBytes != null
        ? _parseSharedStrings(sharedStringsBytes)
        : const <String>[];

    // 3. Parse worksheet rows using sparse cell coordinate letters.
    return _parseWorksheet(sheetBytes, sharedStrings);
  }

  static String _resolveFirstSheetPath(
    Uint8List? Function(String path) readEntryBytes,
  ) {
    final workbookBytes = readEntryBytes('xl/workbook.xml');
    final relsBytes = readEntryBytes('xl/_rels/workbook.xml.rels');
    if (workbookBytes == null || relsBytes == null) {
      return 'xl/worksheets/sheet1.xml';
    }

    try {
      final workbookDoc = XmlDocument.parse(utf8.decode(workbookBytes));
      XmlElement? firstSheet;
      for (final elem in workbookDoc.descendants.whereType<XmlElement>()) {
        if (elem.name.local == 'sheet') {
          firstSheet = elem;
          break;
        }
      }
      if (firstSheet == null) {
        return 'xl/worksheets/sheet1.xml';
      }

      String? rId = firstSheet.getAttribute('r:id');
      if (rId == null || rId.isEmpty) {
        for (final attr in firstSheet.attributes) {
          if (attr.name.local == 'id' && attr.name.prefix == 'r') {
            rId = attr.value;
            break;
          }
        }
      }
      rId ??= firstSheet.getAttribute('id');
      if (rId == null || rId.isEmpty) {
        return 'xl/worksheets/sheet1.xml';
      }

      final relsDoc = XmlDocument.parse(utf8.decode(relsBytes));
      for (final rel in relsDoc.descendants.whereType<XmlElement>()) {
        if (rel.name.local != 'Relationship') continue;
        if (rel.getAttribute('Id') == rId) {
          final target = rel.getAttribute('Target');
          if (target != null && target.isNotEmpty) {
            return _resolveWorkbookTarget(target);
          }
        }
      }
    } catch (_) {
      return 'xl/worksheets/sheet1.xml';
    }

    return 'xl/worksheets/sheet1.xml';
  }

  static String _resolveWorkbookTarget(String target) {
    var cleaned = _normalizeZipPath(target);
    if (cleaned.startsWith('/')) {
      cleaned = cleaned.substring(1);
    }
    if (cleaned.startsWith('../')) {
      cleaned = cleaned.substring(3);
    }
    if (!cleaned.startsWith('xl/')) {
      cleaned = 'xl/$cleaned';
    }
    return cleaned;
  }

  static String _normalizeZipPath(String path) {
    var normalized = path.replaceAll('\\', '/');
    while (normalized.startsWith('./')) {
      normalized = normalized.substring(2);
    }
    return normalized;
  }

  static List<String> _parseSharedStrings(Uint8List bytes) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(utf8.decode(bytes));
    } catch (_) {
      throw const WechatParseException(
        WechatParseErrorCode.invalidXlsx,
        'XLSX 共享字符串表解析失败，请重新从微信导出原始账单',
      );
    }

    final result = <String>[];
    for (final elem in doc.rootElement.childElements) {
      if (elem.name.local == 'si') {
        result.add(extractRichText(elem));
      }
    }
    return result;
  }

  /// Recursively concatenates all body `<t>` descendants inside an `<si>` or
  /// `<is>` element, explicitly skipping `<rPh>` phonetic ruby elements.
  static String extractRichText(XmlElement container) {
    final buffer = StringBuffer();
    void walk(XmlElement element) {
      final local = element.name.local;
      if (local == 'rPh') {
        return;
      }
      if (local == 't') {
        buffer.write(element.innerText);
        return;
      }
      for (final child in element.childElements) {
        walk(child);
      }
    }

    walk(container);
    return buffer.toString();
  }

  static List<WechatSheetRow> _parseWorksheet(
    Uint8List bytes,
    List<String> sharedStrings,
  ) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(utf8.decode(bytes));
    } catch (_) {
      throw const WechatParseException(
        WechatParseErrorCode.invalidXlsx,
        'XLSX 工作表解析失败，请重新从微信导出原始账单',
      );
    }

    XmlElement? sheetData;
    for (final elem in doc.descendants.whereType<XmlElement>()) {
      if (elem.name.local == 'sheetData') {
        sheetData = elem;
        break;
      }
    }
    if (sheetData == null) {
      return const [];
    }

    final rows = <WechatSheetRow>[];
    var fallbackRowNum = 0;

    for (final rowElem in sheetData.childElements) {
      if (rowElem.name.local != 'row') continue;
      final rAttr = rowElem.getAttribute('r');
      final rowNumber =
          (rAttr != null ? int.tryParse(rAttr) : null) ?? (fallbackRowNum + 1);
      fallbackRowNum = rowNumber;

      final sparseValues = <int, String>{};
      final numericCols = <int>{};
      var maxColIdx = -1;
      var lastColIdx = -1;

      for (final cellElem in rowElem.childElements) {
        if (cellElem.name.local != 'c') continue;
        final ref = cellElem.getAttribute('r');
        final colIdx = (ref != null ? columnLettersToIndex(ref) : null) ??
            (lastColIdx + 1);
        lastColIdx = colIdx;
        if (colIdx > maxColIdx) {
          maxColIdx = colIdx;
        }

        final cellType = cellElem.getAttribute('t');
        final extracted = _extractCellValue(
          cellElem,
          cellType: cellType,
          sharedStrings: sharedStrings,
        );
        sparseValues[colIdx] = extracted;
        if (cellType == null || cellType == 'n') {
          numericCols.add(colIdx);
        }
      }

      if (maxColIdx < 0) {
        rows.add(WechatSheetRow(rowNumber: rowNumber, cells: const []));
        continue;
      }

      final dense = List<String>.generate(
        maxColIdx + 1,
        (index) => sparseValues[index] ?? '',
        growable: false,
      );
      rows.add(
        WechatSheetRow(
          rowNumber: rowNumber,
          cells: dense,
          numericColumns: numericCols,
        ),
      );
    }

    return rows;
  }

  static String _extractCellValue(
    XmlElement cellElem, {
    required String? cellType,
    required List<String> sharedStrings,
  }) {
    if (cellType == 'inlineStr') {
      for (final child in cellElem.childElements) {
        if (child.name.local == 'is') {
          return extractRichText(child);
        }
      }
      return '';
    }

    String rawV = '';
    for (final child in cellElem.childElements) {
      if (child.name.local == 'v') {
        rawV = child.innerText;
        break;
      }
    }

    if (cellType == 's') {
      final idx = int.tryParse(rawV.trim());
      if (idx == null || idx < 0 || idx >= sharedStrings.length) {
        return '';
      }
      return sharedStrings[idx];
    }

    if (cellType == 'b') {
      return rawV.trim() == '1' ? 'TRUE' : 'FALSE';
    }

    // For t="str", t="e", t="n", or omitted t: preserve raw <v> text verbatim
    // without passing through double.parse().
    return rawV;
  }

  /// Converts OOXML cell coordinates such as `"I3"` or `"AB20"` to a 0-based
  /// column index (`A -> 0`, `Z -> 25`, `AA -> 26`, `AB -> 27`).
  static int? columnLettersToIndex(String cellRef) {
    final match = _cellColRegex.firstMatch(cellRef.trim());
    if (match == null) return null;
    final letters = match.group(1)!.toUpperCase();
    var index = 0;
    for (var i = 0; i < letters.length; i++) {
      index = index * 26 + (letters.codeUnitAt(i) - 64);
    }
    return index - 1;
  }
}
