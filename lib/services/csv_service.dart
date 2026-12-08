import 'dart:convert';
import 'dart:io';
import 'package:csv/csv.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../models/keyword_reply.dart';
import '../models/menu_node.dart';

class CsvService {
  /// Membaca string CSV format WhatsAuto menjadi list of MenuNode
  static List<MenuNode> parseWhatsAutoCsv(String csvContent) {
    if (csvContent.trim().isEmpty) return [];

    // Parse CSV dengan dukungan multiline teks dan tanda kutip
    final List<List<dynamic>> rows = const CsvToListConverter(
      shouldParseNumbers: false,
      allowInvalid: true,
      eol: '\n',
    ).convert(csvContent);

    final List<MenuNode> nodes = [];
    for (final row in rows) {
      if (row.length >= 4) {
        final id = row[0]?.toString().trim() ?? '';
        final text = row[1]?.toString() ?? '';
        final parentId = row[2]?.toString().trim() ?? 'parent';
        final type = int.tryParse(row[3]?.toString().trim() ?? '2') ?? 2;

        if (id.isNotEmpty) {
          nodes.add(MenuNode(
            id: id,
            text: text,
            parentId: parentId,
            type: type,
          ));
        }
      }
    }
    return nodes;
  }

  /// Mengonversi list of MenuNode menjadi string CSV format WhatsAuto yang 100% kompatibel
  static String exportToWhatsAutoCsv(List<MenuNode> nodes) {
    final sb = StringBuffer();
    for (final n in nodes) {
      final safeText = n.text.replaceAll('"', '""');
      final safeParent = n.parentId.replaceAll('"', '""');
      sb.writeln('"${n.id}","$safeText","$safeParent",${n.type}');
    }
    return sb.toString().trim();
  }

  /// Memuat sampel CSV bawaan Kaido dari assets jika database lokal masih kosong
  static Future<List<MenuNode>> loadDefaultSampleCsv() async {
    try {
      final raw = await rootBundle.loadString('assets/sample_menu.csv');
      return parseWhatsAutoCsv(raw);
    } catch (e) {
      print('Load default sample CSV error: $e');
      return [];
    }
  }

  /// Menyimpan CSV ke file download
  static Future<String> saveCsvToDownload(List<MenuNode> nodes) async {
    final csvString = exportToWhatsAutoCsv(nodes);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final targetPath = '/sdcard/Download/WhatsAuto_Menu_$timestamp.csv';
    final file = File(targetPath);
    await file.writeAsString(csvString, encoding: utf8);
    return targetPath;
  }

  // =========================================================================
  // Import / Export CSV Balasan Kata Kunci (Keyword Replies)
  // =========================================================================

  static String _escapeCsvField(String value) {
    final safe = value.replaceAll('"', '""');
    return '"$safe"';
  }

  static bool _parseBoolField(String raw, {bool defaultValue = false}) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty) return defaultValue;
    if (v == 'true' || v == '1' || v == 'ya' || v == 'yes' || v == 'aktif' || v == 'hidup' || v == 'on') {
      return true;
    }
    if (v == 'false' || v == '0' || v == 'tidak' || v == 'no' || v == 'nonaktif' || v == 'mati' || v == 'off') {
      return false;
    }
    return defaultValue;
  }

  static bool _parseExactMatchField(String raw) {
    final v = raw.trim().toLowerCase();
    if (v.isEmpty) return true;
    if (v == 'contains' ||
        v == 'mengandung' ||
        v == 'sebagian' ||
        v == 'partial' ||
        v == '1' ||
        v == 'false' ||
        v == 'tidak') {
      return false;
    }
    return true;
  }

  /// Membaca string CSV menjadi list of KeywordReply.
  /// Mendukung format 2 kolom (Kata Kunci, Balasan) hingga format lengkap 8 kolom.
  static List<KeywordReply> parseKeywordRepliesCsv(String csvContent) {
    final cleaned = csvContent
        .replaceFirst('\uFEFF', '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .trim();
    if (cleaned.isEmpty) return [];

    final List<List<dynamic>> rows = const CsvToListConverter(
      shouldParseNumbers: false,
      allowInvalid: true,
      eol: '\n',
    ).convert(cleaned);

    if (rows.isEmpty) return [];

    int startIndex = 0;
    final firstCell = rows.first.isNotEmpty
        ? rows.first[0].toString().trim().toLowerCase()
        : '';
    if (firstCell.contains('kata kunci') ||
        firstCell.contains('keyword') ||
        firstCell.contains('incoming') ||
        firstCell.contains('pesan masuk') ||
        firstCell == 'pola') {
      startIndex = 1;
    }

    final baseMicros = DateTime.now().microsecondsSinceEpoch;
    final List<KeywordReply> rules = [];

    for (int i = startIndex; i < rows.length; i++) {
      final row = rows[i];
      if (row.isEmpty) continue;

      final incomingKeywords = row[0]?.toString().trim() ?? '';
      if (incomingKeywords.isEmpty) continue;

      final replyMessage = row.length > 1 ? (row[1]?.toString() ?? '') : '';
      final isExactMatch = row.length > 2
          ? _parseExactMatchField(row[2]?.toString() ?? '')
          : true;
      final isEnabled = row.length > 3
          ? _parseBoolField(row[3]?.toString() ?? '', defaultValue: true)
          : true;
      final useMenuReply = row.length > 4
          ? _parseBoolField(row[4]?.toString() ?? '', defaultValue: false)
          : false;
      final rawProjectId = row.length > 5 ? row[5]?.toString().trim() ?? '' : '';
      final targetMenuProjectId = rawProjectId.isEmpty ? null : rawProjectId;
      final useWebhook = row.length > 6
          ? _parseBoolField(row[6]?.toString() ?? '', defaultValue: false)
          : false;
      final useGoogleSheets = row.length > 7
          ? _parseBoolField(row[7]?.toString() ?? '', defaultValue: false)
          : false;

      rules.add(KeywordReply(
        id: 'kw_csv_${baseMicros}_$i',
        incomingKeywords: incomingKeywords,
        replyMessage: replyMessage,
        isExactMatch: isExactMatch,
        isEnabled: isEnabled,
        useMenuReply: useMenuReply,
        targetMenuProjectId: targetMenuProjectId,
        useWebhook: useWebhook,
        useGoogleSheets: useGoogleSheets,
      ));
    }

    return rules;
  }

  /// Mengonversi list of KeywordReply menjadi string CSV ber-header yang siap diedit di Excel/Sheets.
  static String exportKeywordRepliesToCsv(List<KeywordReply> rules) {
    final sb = StringBuffer();
    sb.writeln([
      'Kata Kunci',
      'Balasan',
      'Pencocokan',
      'Aktif',
      'Menu Balas',
      'ID Proyek Menu',
      'Web Server',
      'Google Sheets',
    ].map(_escapeCsvField).join(','));

    for (final rule in rules) {
      sb.writeln([
        rule.incomingKeywords,
        rule.replyMessage,
        rule.isExactMatch ? 'Cocokan Tepat' : 'Mengandung',
        rule.isEnabled ? 'Aktif' : 'Nonaktif',
        rule.useMenuReply ? 'Ya' : 'Tidak',
        rule.targetMenuProjectId ?? '',
        rule.useWebhook ? 'Ya' : 'Tidak',
        rule.useGoogleSheets ? 'Ya' : 'Tidak',
      ].map(_escapeCsvField).join(','));
    }

    return sb.toString().trimRight();
  }

  /// Menyimpan CSV Kata Kunci ke folder Download (fallback ke folder dokumen aplikasi jika gagal).
  static Future<String> saveKeywordCsvToDownload(List<KeywordReply> rules) async {
    final csvString = exportKeywordRepliesToCsv(rules);
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final fileName = 'WhatsAuto_Keywords_$timestamp.csv';
    final downloadPath = '/sdcard/Download/$fileName';

    try {
      final file = File(downloadPath);
      await file.writeAsString(csvString, encoding: utf8);
      return downloadPath;
    } catch (_) {
      final dir = await getApplicationDocumentsDirectory();
      final fallbackFile = File('${dir.path}/$fileName');
      await fallbackFile.writeAsString(csvString, encoding: utf8);
      return fallbackFile.path;
    }
  }

  /// Menyimpan CSV Kata Kunci ke direktori sementara untuk dibagikan via Share Sheet.
  static Future<String> saveKeywordCsvTemp(List<KeywordReply> rules) async {
    final csvString = exportKeywordRepliesToCsv(rules);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/WhatsAuto_Keywords.csv');
    await file.writeAsString(csvString, encoding: utf8);
    return file.path;
  }
}
