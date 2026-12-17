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
}
