import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class DriveSpreadsheetItem {
  final String id;
  final String name;
  final String modifiedTime;

  DriveSpreadsheetItem({
    required this.id,
    required this.name,
    required this.modifiedTime,
  });
}

class GoogleSheetsAuthService {
  static const List<String> _scopes = [
    'email',
    'https://www.googleapis.com/auth/drive.readonly',
    'https://www.googleapis.com/auth/spreadsheets.readonly',
  ];

  static final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: _scopes);

  static String extractSpreadsheetId(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final urlMatch = RegExp(r'/spreadsheets/d/([a-zA-Z0-9-_]+)').firstMatch(trimmed);
    if (urlMatch != null) return urlMatch.group(1)!;
    return trimmed;
  }

  static Future<GoogleSignInAccount?> getCurrentAccount() async {
    if (_googleSignIn.currentUser != null) return _googleSignIn.currentUser;
    try {
      return await _googleSignIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getSavedEmail() async {
    final current = await getCurrentAccount();
    if (current != null) return current.email;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('google_account_email');
  }

  static Future<GoogleSignInAccount?> signIn({bool forceAccountPicker = false}) async {
    if (forceAccountPicker) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    final account = await _googleSignIn.signIn();
    if (account != null) {
      await _persistAccountToken(account);
    }
    return account;
  }

  static Future<void> signOut() async {
    try {
      await _googleSignIn.disconnect();
    } catch (_) {
      try {
        await _googleSignIn.signOut();
      } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('google_account_email');
    await prefs.remove('google_access_token');
  }

  static Future<String?> _persistAccountToken(GoogleSignInAccount account) async {
    final auth = await account.authentication;
    final token = auth.accessToken;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('google_account_email', account.email);
    if (token != null && token.isNotEmpty) {
      await prefs.setString('google_access_token', token);
    }
    return token;
  }

  static Future<String?> _getFreshAccessToken() async {
    final account = await getCurrentAccount();
    if (account == null) return null;
    return await _persistAccountToken(account);
  }

  static Future<List<DriveSpreadsheetItem>> listSpreadsheets({String query = ''}) async {
    final token = await _getFreshAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Belum login akun Google.');
    }

    final safeQ = query.trim().replaceAll("'", "\\'");
    final driveQuery = safeQ.isEmpty
        ? "mimeType='application/vnd.google-apps.spreadsheet' and trashed=false"
        : "mimeType='application/vnd.google-apps.spreadsheet' and trashed=false and name contains '$safeQ'";

    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': driveQuery,
      'fields': 'files(id,name,modifiedTime)',
      'orderBy': 'modifiedTime desc',
      'pageSize': '50',
    });

    final resp = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 12));

    if (resp.statusCode != 200) {
      throw Exception('Gagal memuat Google Drive (${resp.statusCode}): ${resp.body}');
    }

    final map = json.decode(resp.body) as Map<String, dynamic>;
    final files = (map['files'] as List<dynamic>? ?? []);
    return files.whereType<Map>().map((f) {
      return DriveSpreadsheetItem(
        id: (f['id'] ?? '').toString(),
        name: (f['name'] ?? 'Tanpa Nama').toString(),
        modifiedTime: (f['modifiedTime'] ?? '').toString(),
      );
    }).toList();
  }

  static Future<List<String>> listSheetTabs(String rawSpreadsheetId) async {
    final sheetId = extractSpreadsheetId(rawSpreadsheetId);
    if (sheetId.isEmpty) return [];
    final token = await _getFreshAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Belum login akun Google.');
    }

    final uri = Uri.https(
      'sheets.googleapis.com',
      '/v4/spreadsheets/$sheetId',
      {'fields': 'sheets.properties.title'},
    );
    final resp = await http.get(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 12));

    if (resp.statusCode != 200) {
      throw Exception('Gagal mengambil nama sheet (${resp.statusCode}). Pastikan Google Sheets API sudah aktif di Google Cloud.');
    }
    final map = json.decode(resp.body) as Map<String, dynamic>;
    final sheets = (map['sheets'] as List<dynamic>? ?? []);
    return sheets
        .whereType<Map>()
        .map((s) => ((s['properties'] as Map?)?['title'] ?? '').toString())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  static int _colToIdx(String col) {
    final clean = col.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
    if (clean.isEmpty) return 0;
    int idx = 0;
    for (int i = 0; i < clean.length; i++) {
      idx = idx * 26 + (clean.codeUnitAt(i) - 64);
    }
    return idx > 0 ? idx - 1 : 0;
  }

  static List<List<String>> _parseCsv(String csv) {
    final rows = <List<String>>[];
    final row = <String>[];
    final cell = StringBuffer();
    bool inQ = false;
    for (int i = 0; i < csv.length; i++) {
      final c = csv[i];
      if (inQ) {
        if (c == '"') {
          if (i + 1 < csv.length && csv[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQ = false;
          }
        } else {
          cell.write(c);
        }
      } else if (c == '"') {
        inQ = true;
      } else if (c == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (c == '\n' || c == '\r') {
        if (c == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') i++;
        row.add(cell.toString());
        cell.clear();
        if (row.any((e) => e.isNotEmpty)) rows.add(List<String>.from(row));
        row.clear();
      } else {
        cell.write(c);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString());
      if (row.any((e) => e.isNotEmpty)) rows.add(List<String>.from(row));
    }
    return rows;
  }

  static Future<String> testSheetLookup({
    required String rawSpreadsheetId,
    required String sheetName,
    required String matchCol,
    required String replyCol,
    required String sampleQuery,
    required String matchType,
    required bool reverseMatch,
    required String template,
  }) async {
    final sheetId = extractSpreadsheetId(rawSpreadsheetId);
    if (sheetId.isEmpty) return '⚠️ ID Spreadsheet masih kosong.';

    List<List<String>>? rows;
    String sourceLabel = '';

    final token = await _getFreshAccessToken();
    if (token != null && token.isNotEmpty) {
      try {
        final range = sheetName.trim().isNotEmpty ? '${Uri.encodeComponent(sheetName.trim())}!A:Z' : 'A:Z';
        final uri = Uri.parse('https://sheets.googleapis.com/v4/spreadsheets/$sheetId/values/$range');
        final resp = await http.get(uri, headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 10));
        if (resp.statusCode == 200) {
          final map = json.decode(resp.body) as Map<String, dynamic>;
          final vals = (map['values'] as List<dynamic>? ?? []);
          rows = vals.whereType<List>().map((r) => r.map((e) => e.toString()).toList()).toList();
          sourceLabel = 'Google Sheets API (Akun Google)';
        }
      } catch (_) {}
    }

    if (rows == null) {
      final sheetParam = sheetName.trim().isNotEmpty ? '&sheet=${Uri.encodeComponent(sheetName.trim())}' : '';
      final uri = Uri.parse('https://docs.google.com/spreadsheets/d/$sheetId/gviz/tq?tqx=out:csv$sheetParam');
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        return '❌ Gagal membaca Spreadsheet (HTTP ${resp.statusCode}). Pastikan sudah login Google atau bagikan file sebagai "Siapa saja yang memiliki link → Pelihat".';
      }
      rows = _parseCsv(resp.body);
      sourceLabel = 'GViz CSV Publik';
    }

    if (rows.isEmpty) return '⚠️ Spreadsheet terbaca ($sourceLabel), tetapi kosong (0 baris).';

    final mIdx = _colToIdx(matchCol);
    final rIdx = _colToIdx(replyCol);
    final qLower = sampleQuery.trim().toLowerCase();

    for (int i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (mIdx >= row.length) continue;
      final cLower = row[mIdx].trim().toLowerCase();
      if (cLower.isEmpty) continue;
      final target = reverseMatch ? cLower : qLower;
      final query = reverseMatch ? qLower : cLower;
      bool matched = false;
      if (matchType == 'pattern') {
        matched = target.contains(query) || query.contains(target);
      } else {
        matched = target == query;
      }
      if (matched) {
        final replyCell = rIdx < row.length ? row[rIdx].trim() : '';
        final out = (template.trim().isEmpty ? '%sheet_result%' : template)
            .replaceAll(RegExp(r'%sheet_result%', caseSensitive: false), replyCell);
        return '✅ Cocok di Baris ${i + 1} ($sourceLabel, ${rows.length} baris total):\n\n$out';
      }
    }

    return 'ℹ️ Spreadsheet terbaca sukses ($sourceLabel, ${rows.length} baris), tetapi tidak ada baris di Kolom ${matchCol.toUpperCase()} yang cocok dengan "$sampleQuery".';
  }
}
