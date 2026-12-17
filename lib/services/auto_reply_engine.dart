import '../models/menu_node.dart';
import '../models/app_settings.dart';
import '../models/keyword_reply.dart';
import '../models/spreadsheet_model.dart';
import 'webhook_service.dart';
import 'ai_service.dart';

class AutoReplyEngine {
  final List<MenuNode> nodes;
  final List<KeywordReply> keywordReplies;
  final List<SheetReplyItem> sheetItems;
  final bool isSheetEnabled;
  final AppSettings settings;
  final Map<String, List<MenuNode>> projectNodes; // projectId -> nodes
  static const String multiReplySeparator = '\u001E<<MAONE_NEXT_CHAT>>\u001E';
  final Map<String, String> _sessions = {}; // senderId -> 'idle', 'parent', or '<node_id>'
  final Map<String, String> _sessionProjects = {}; // senderId -> '<project_id>'
  final Map<String, String> _sessionRulePaths = {}; // senderKey -> 'ruleId/subRuleId'
  final Map<String, DateTime> _lastChatTime = {};
  final Map<String, DateTime> _defaultRepliedTime = {};

  AutoReplyEngine({
    required this.nodes,
    this.keywordReplies = const [],
    this.sheetItems = const [],
    this.isSheetEnabled = false,
    required this.settings,
    this.projectNodes = const {},
  });

  static Map<String, String> resolveSenderAndDateTime({
    required String senderId,
    DateTime? now,
    String? incomingMessage,
  }) {
    final current = now ?? DateTime.now();

    // 1. Bersihkan karakter tersembunyi Unicode WhatsApp (\u200e, \u2068, \u2069)
    var cleanName = senderId.replaceAll(RegExp(r'[\u200e\u2068\u2069]'), '').trim();
    if (cleanName.startsWith('~')) {
      cleanName = cleanName.substring(1).trim();
    }

    // Ekstraksi nama jika format grup WhatsApp ("Pengirim @ Grup" atau "Grup: Pengirim")
    if (cleanName.contains('@') && cleanName.indexOf('@') > 1) {
      cleanName = cleanName.substring(0, cleanName.indexOf('@') - 1).trim();
    } else if (cleanName.contains(':') && !cleanName.startsWith('+')) {
      cleanName = cleanName.substring(cleanName.lastIndexOf(':') + 1).trim();
    }

    // Jika hanya nomor telepon (angka, +, spasi, minus, kurung), fallback ke 'Kak'
    final isPhone = RegExp(r'^[+0-9\s\-()]+$').hasMatch(cleanName);
    final displayName = (isPhone || cleanName.isEmpty) ? 'Kak' : cleanName;

    final parts = displayName.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final firstName = parts.isNotEmpty ? parts.first : displayName;
    final lastName = parts.length > 1 ? parts.sublist(1).join(' ') : '';

    // 2. Format jam & tanggal Indonesia hari ini (Persis WhatsAuto dd-MM-yyyy / format lokal)
    final jam = '${current.hour.toString().padLeft(2, '0')}:${current.minute.toString().padLeft(2, '0')}';
    const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final hari = days[current.weekday - 1];
    final tanggal = '${current.day} ${months[current.month - 1]} ${current.year}';
    final tanggalSingkat = '${current.day.toString().padLeft(2, '0')}-${current.month.toString().padLeft(2, '0')}-${current.year}';

    return {
      'nama': displayName,
      'nama_depan': firstName,
      'nama_belakang': lastName,
      'jam': jam,
      'tanggal': tanggal,
      'tanggal_singkat': tanggalSingkat,
      'hari': hari,
      'pesan': incomingMessage ?? '',
    };
  }

  static String applyTags(
    String template, {
    required String senderId,
    DateTime? now,
    String? incomingMessage,
  }) {
    final tags = resolveSenderAndDateTime(
      senderId: senderId,
      now: now,
      incomingMessage: incomingMessage,
    );
    var rep = template;

    // Dukung kurung kurawal ganda {{...}} MAUPUN kurung kurawal tunggal {...} persis WhatsAuto asli
    rep = rep.replaceAll(RegExp(r'\{\{?nama\}?\}', caseSensitive: false), tags['nama']!);
    rep = rep.replaceAll(RegExp(r'\{\{?name\}?\}', caseSensitive: false), tags['nama']!);

    rep = rep.replaceAll(RegExp(r'\{\{?nama_depan\}?\}', caseSensitive: false), tags['nama_depan']!);
    rep = rep.replaceAll(RegExp(r'\{\{?nama depan\}?\}', caseSensitive: false), tags['nama_depan']!);
    rep = rep.replaceAll(RegExp(r'\{\{?first_name\}?\}', caseSensitive: false), tags['nama_depan']!);
    rep = rep.replaceAll(RegExp(r'\{\{?first name\}?\}', caseSensitive: false), tags['nama_depan']!);

    rep = rep.replaceAll(RegExp(r'\{\{?nama_belakang\}?\}', caseSensitive: false), tags['nama_belakang']!);
    rep = rep.replaceAll(RegExp(r'\{\{?nama belakang\}?\}', caseSensitive: false), tags['nama_belakang']!);
    rep = rep.replaceAll(RegExp(r'\{\{?last_name\}?\}', caseSensitive: false), tags['nama_belakang']!);
    rep = rep.replaceAll(RegExp(r'\{\{?last name\}?\}', caseSensitive: false), tags['nama_belakang']!);

    rep = rep.replaceAll(RegExp(r'\{\{?jam\}?\}', caseSensitive: false), tags['jam']!);
    rep = rep.replaceAll(RegExp(r'\{\{?time\}?\}', caseSensitive: false), tags['jam']!);

    rep = rep.replaceAll(RegExp(r'\{\{?tanggal\}?\}', caseSensitive: false), tags['tanggal']!);
    rep = rep.replaceAll(RegExp(r'\{\{?date\}?\}', caseSensitive: false), tags['tanggal']!);

    rep = rep.replaceAll(RegExp(r'\{\{?hari\}?\}', caseSensitive: false), tags['hari']!);

    rep = rep.replaceAll(RegExp(r'\{\{?pesan\}?\}', caseSensitive: false), tags['pesan']!);
    rep = rep.replaceAll(RegExp(r'\{\{?message\}?\}', caseSensitive: false), tags['pesan']!);
    rep = rep.replaceAll(RegExp(r'%name%', caseSensitive: false), tags['nama']!);

    return rep;
  }

  void resetSession(String senderId) {
    _sessions[senderId] = 'idle';
    _sessionProjects.remove(senderId);
    final key = _canonicalSenderKey(senderId);
    _sessionRulePaths.remove(key);
    _lastChatTime.remove(key);
    _defaultRepliedTime.remove(key);
  }

  static String _normalizePhoneDigits(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0') && digits.length >= 9) {
      return '62${digits.substring(1)}';
    }
    return digits;
  }

  static String _canonicalSenderKey(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069\u00a0]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s*\(\d+(?:\s+[^)]+)?\)$'), '')
        .trim();
    if (RegExp(r'^[+0-9\s\-()]+$').hasMatch(cleaned)) {
      final digits = _normalizePhoneDigits(cleaned);
      if (digits.length >= 7) return 'phone_$digits';
    }
    return cleaned.toLowerCase();
  }

  static bool _isSenderInList(String sender, List<String> entries) {
    if (entries.isEmpty) return false;
    final senderLower = sender.trim().toLowerCase();
    final senderDigits = _normalizePhoneDigits(sender);
    for (final rawEntry in entries) {
      final entry = rawEntry.trim();
      if (entry.isEmpty) continue;
      final namePart = entry.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim().toLowerCase();
      final phoneMatch = RegExp(r'\(([^)]+)\)').firstMatch(entry);
      final phonePart = phoneMatch?.group(1) ?? entry;

      if (namePart.isNotEmpty && (senderLower == namePart || (namePart.length >= 3 && senderLower.contains(namePart)))) {
        return true;
      }
      final entryDigits = _normalizePhoneDigits(phonePart);
      if (entryDigits.length >= 6 && senderDigits.isNotEmpty && senderDigits == entryDigits) {
        return true;
      }
    }
    return false;
  }

  String wrapHeaderFooter(String reply) {
    if (reply.trim().isEmpty) return reply;
    var res = reply;
    if (settings.enableReplyHeader && settings.replyHeaderText.trim().isNotEmpty) {
      res = '${settings.replyHeaderText.trim()}\n$res';
    }
    if (settings.enableReplyFooter && settings.replyFooterText.trim().isNotEmpty) {
      res = '$res\n${settings.replyFooterText.trim()}';
    }
    return res;
  }

  String processMessage({
    required String senderId,
    required String incomingMessage,
    bool isGroup = false,
  }) {
    final rawReply = _computeRawReply(
      senderId: senderId,
      incomingMessage: incomingMessage,
      isGroup: isGroup,
    );
    if (rawReply.trim().isEmpty) return '';
    return wrapHeaderFooter(rawReply);
  }

  Future<String> processMessageAsync({
    required String senderId,
    required String incomingMessage,
    bool isGroup = false,
  }) async {
    final effectiveIsGroup = isGroup || senderId.contains('@') || (senderId.contains(':') && !senderId.startsWith('+'));
    final canAiReply = settings.aiReplyEnabled && (effectiveIsGroup ? settings.aiReplyGroup : settings.aiReplyPersonal);

    var rawReply = _computeRawReply(
      senderId: senderId,
      incomingMessage: incomingMessage,
      isGroup: effectiveIsGroup,
    );
    if (rawReply == '🌐 [Pesan diproses via Web Server]') {
      final cleanMsg = incomingMessage.replaceAll(RegExp(r'[\u200e\u2068\u2069]'), '').trim();
      final webhookUrl = settings.serverWebhookUrl.trim();
      if (webhookUrl.isNotEmpty) {
        try {
          final hookReply = await WebhookService.sendWebhook(
            webhookUrl: webhookUrl,
            sender: senderId,
            message: cleanMsg,
          );
          if (hookReply.isNotEmpty) {
            rawReply = hookReply;
          } else {
            rawReply = '⚠️ Webhook terhubung namun server mengembalikan respon kosong.';
          }
        } catch (e) {
          rawReply = '❌ Gagal memanggil Webhook Server: $e';
        }
      } else {
        rawReply = '⚠️ URL Webhook belum diatur di menu Webhook Server.';
      }
    } else if (rawReply == '🤖 [Balasan otomatis oleh AI]') {
      if (!canAiReply) {
        rawReply = '';
      } else {
        final cleanMsg = incomingMessage.replaceAll(RegExp(r'[\u200e\u2068\u2069]'), '').trim();
        try {
          final aiReply = await AiService.generateReply(
            incomingMessage: cleanMsg,
            settings: settings,
            senderName: senderId,
            throwOnError: true,
          );
          if (aiReply.isNotEmpty) {
            rawReply = aiReply;
          } else {
            rawReply = '⚠️ Respon AI kosong. Silakan periksa koneksi atau API Key Anda.';
          }
        } catch (e) {
          rawReply = '❌ [Error AI]: ${e.toString().replaceFirst("Exception: ", "")}';
        }
      }
    }
    if (rawReply.trim().isEmpty) return '';
    return wrapHeaderFooter(rawReply);
  }

  /// Memecah kata kunci dengan berbagai pemisah: //, koma, pipe (|), baris baru, atau titik koma (;)
  static List<String> parseKeywordList(String rawKeywords) {
    return rawKeywords
        .split(RegExp(r'//|,|\||\n|;'))
        .map((k) => k.replaceAll(RegExp(r'''["'?!.]'''), '').trim().toLowerCase())
        .where((k) => k.isNotEmpty)
        .toList();
  }

  /// Evaluasi kecocokan 'Contains' (Mengandung) yang aman dengan boundary check.
  /// Mencegah kata pendek (misal 'ass') memicu kata panjang tak bersalah (misal 'classic', 'asset', 'password'),
  /// atau kata pendek 'as' memicu 'nasabah'.
  static bool matchesContains(String text, String paddedText, String kw) {
    if (kw == '*' || kw.isEmpty) return false;
    final cleanKw = kw.replaceAll(RegExp(r'''["'?!.]'''), '').trim().toLowerCase();
    if (cleanKw.isEmpty) return false;

    // 1. Cek kecocokan kata utuh dengan spasi (padded)
    if (paddedText.contains(' $kw ') || paddedText.contains(' $cleanKw ')) return true;

    // 2. Word boundary regex: pastikan dipisahkan oleh spasi, simbol, atau batas awal/akhir kalimat
    try {
      final boundaryRegex = RegExp(r'(^|\s|[^\w])' + RegExp.escape(cleanKw) + r'($|\s|[^\w])', caseSensitive: false);
      if (boundaryRegex.hasMatch(text)) return true;
    } catch (_) {}

    // 3. Fallback hanya untuk kata kunci panjang (>= 5 huruf)
    if (cleanKw.length >= 5 && text.contains(cleanKw)) return true;

    return false;
  }

  String _computeRawReply({
    required String senderId,
    required String incomingMessage,
    bool isGroup = false,
  }) {
    if (settings.replyTimeMode == 'pause') {
      return '';
    }

    // Filter Target & Pengecualian Kontak (konsisten dengan service Android)
    final isPhoneNumber = senderId.replaceAll(RegExp(r'[+0-9\s\-()]'), '').isEmpty;
    if (settings.replyTo == 'except_phone' && !isPhoneNumber) {
      return '';
    }
    if (settings.replyTo == 'contacts') {
      if (settings.selectedContacts.isNotEmpty) {
        if (!_isSenderInList(senderId, settings.selectedContacts)) return '';
      } else if (isPhoneNumber) {
        return '';
      }
    }
    if (settings.replyTo == 'except_contacts' && _isSenderInList(senderId, settings.excludedContacts)) {
      return '';
    }

    final now = DateTime.now();
    final senderKey = _canonicalSenderKey(senderId);
    final prevChat = _lastChatTime[senderKey];
    _lastChatTime[senderKey] = now;

    // Bersihkan karakter Unicode tersembunyi WhatsApp (\u200e, \u2068, \u2069)
    final cleanMsg = incomingMessage.replaceAll(RegExp(r'[\u200e\u2068\u2069]'), '').trim();
    final lowerMsg = cleanMsg.toLowerCase();
    // Normalisasi tanda baca persis WhatsAuto: buang [?!.\n]
    final normalizedMsg = cleanMsg.replaceAll(RegExp(r'[?!.\n]'), '').trim().toLowerCase();
    final paddedMsg = " $normalizedMsg ";
    final currentParent = _sessions[senderId] ?? 'idle';

    // =========================================================================
    // FASE 1: Cek Balasan Kata Kunci (Keyword Replies) TERLEBIH DAHULU
    // Persis WhatsAuto resmi: kata kunci selalu memiliki prioritas lebih tinggi daripada menu
    // =========================================================================
    // =========================================================================
    // FASE 1: Mesin Aturan Terpadu (Exact / Kemiripan / Pola * / RegEx $1..$9 + Cabang + Multi-Balasan)
    // =========================================================================
    double levenshteinSimilarity(String a, String b) {
      if (a == b) return 1.0;
      if (a.isEmpty || b.isEmpty) return 0.0;
      final m = a.length;
      final n = b.length;
      var prev = List<int>.generate(n + 1, (i) => i);
      var curr = List<int>.filled(n + 1, 0);
      for (int i = 1; i <= m; i++) {
        curr[0] = i;
        for (int j = 1; j <= n; j++) {
          final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
          final ins = curr[j - 1] + 1;
          final del = prev[j] + 1;
          final sub = prev[j - 1] + cost;
          curr[j] = ins < del ? (ins < sub ? ins : sub) : (del < sub ? del : sub);
        }
        final tmp = prev;
        prev = curr;
        curr = tmp;
      }
      final maxLen = m > n ? m : n;
      return 1.0 - (prev[n] / maxLen);
    }

    bool matchesWildcardPattern(String text, String pattern) {
      final p = pattern.trim().toLowerCase();
      if (p.isEmpty) return false;
      if (!p.contains('*')) {
        return text.contains(p) || matchesContains(normalizedMsg, paddedMsg, p);
      }
      final escaped = p.split('*').map(RegExp.escape).join('.*');
      try {
        return RegExp('^$escaped\$', caseSensitive: false, dotAll: true).hasMatch(text);
      } catch (_) {
        return false;
      }
    }

    List<String>? matchRuleGroups(KeywordReply rule, String targetType) {
      if (!rule.isEnabled) return null;
      var mt = rule.matchType.isNotEmpty
          ? rule.matchType
          : (rule.incomingKeywords.trim() == '*'
              ? 'all'
              : (rule.isExactMatch ? 'exact' : 'pattern'));
      if (mt == 'contains') mt = 'pattern';
      if (mt != targetType) return null;
      if (rule.targetScope == 'individual' && isGroup) return null;
      if (rule.targetScope == 'group' && !isGroup) return null;
      if (rule.ignoredContacts.isNotEmpty && _isSenderInList(senderId, rule.ignoredContacts)) return null;
      if (rule.specificContacts.isNotEmpty && !_isSenderInList(senderId, rule.specificContacts)) return null;
      if (rule.scheduleEnabled) {
        if (rule.scheduleDays.isNotEmpty && !rule.scheduleDays.contains(now.weekday)) {
          return null;
        }
        if (!rule.scheduleAllDay) {
          final sp = rule.scheduleStart.split(':');
          final ep = rule.scheduleEnd.split(':');
          if (sp.length == 2 && ep.length == 2) {
            final startMin = (int.tryParse(sp[0]) ?? 0) * 60 + (int.tryParse(sp[1]) ?? 0);
            final endMin = (int.tryParse(ep[0]) ?? 23) * 60 + (int.tryParse(ep[1]) ?? 59);
            final nowMin = now.hour * 60 + now.minute;
            final inside = startMin <= endMin
                ? (nowMin >= startMin && nowMin <= endMin)
                : (nowMin >= startMin || nowMin <= endMin);
            if (!inside) return null;
          }
        }
      }
      final rawKw = rule.incomingKeywords.trim();
      if (rawKw.isEmpty) return null;
      if (mt == 'all') return const [];
      if (mt == 'regex') {
        try {
          final m = RegExp(rawKw, caseSensitive: false).firstMatch(cleanMsg);
          if (m == null) return null;
          return List<String>.generate(m.groupCount + 1, (i) => m.group(i) ?? '');
        } catch (_) {
          return null;
        }
      }
      final keywords = parseKeywordList(rawKw);
      if (mt == 'exact') {
        return keywords.any((k) => k != '*' && (k == lowerMsg || k == normalizedMsg)) ? const [] : null;
      }
      if (mt == 'similarity') {
        final ok = keywords.any((k) {
          if (k == '*' || k.isEmpty) return false;
          final simRaw = levenshteinSimilarity(lowerMsg, k);
          final simNorm = levenshteinSimilarity(normalizedMsg, k.replaceAll(RegExp(r'[?!.\n]'), '').trim());
          return (simRaw > simNorm ? simRaw : simNorm) >= 0.72;
        });
        return ok ? const [] : null;
      }
      return keywords.any((k) => k != '*' && matchesWildcardPattern(lowerMsg, k)) ? const [] : null;
    }

    String applyRegexGroups(String template, List<String> groups) {
      if (groups.length <= 1) return template;
      var out = template;
      for (int g = groups.length - 1; g >= 1; g--) {
        out = out.replaceAll('\$$g', groups[g]);
      }
      return out;
    }

    List<KeywordReply>? findSubRulesForPath(String path) {
      if (path.isEmpty) return null;
      final parts = path.split('/').where((p) => p.isNotEmpty).toList();
      List<KeywordReply> currentList = keywordReplies;
      KeywordReply? found;
      for (final part in parts) {
        final idx = currentList.indexWhere((r) => r.id == part);
        if (idx == -1) return null;
        found = currentList[idx];
        currentList = found.subRules;
      }
      return found?.subRules;
    }

    String? runRule(KeywordReply rule, String nextPath, List<String> groups) {
      final hasActiveSub = rule.subRules.any((s) => s.isEnabled);
      void syncSession() {
        _sessions[senderId] = 'idle';
        _sessionProjects.remove(senderId);
        final jumpPath = rule.jumpToRulePath?.trim() ?? '';
        if (jumpPath.isNotEmpty) {
          _sessionRulePaths[senderKey] = jumpPath;
        } else if (hasActiveSub) {
          _sessionRulePaths[senderKey] = nextPath;
        } else {
          _sessionRulePaths.remove(senderKey);
        }
      }

      if (rule.useMenuReply && !hasActiveSub) {
        final targetProjId = (rule.targetMenuProjectId != null && rule.targetMenuProjectId!.isNotEmpty)
            ? rule.targetMenuProjectId!
            : 'default_main';
        final targetNodes = projectNodes[targetProjId] ?? nodes;
        _sessionProjects[senderId] = targetProjId;
        _sessions[senderId] = 'parent';
        _sessionRulePaths.remove(senderKey);
        final menuText = renderMenu('parent', customNodes: targetNodes);
        final rep = applyTags(applyRegexGroups(rule.replyMessage, groups), senderId: senderId, incomingMessage: cleanMsg);
        return (rep.trim().isEmpty || rep.trim() == 'Menu Balas') ? menuText : '$rep\n\n$menuText';
      }
      if (rule.replySource == 'ignore') {
        syncSession();
        return '__MAONE_IGNORE__';
      }
      if (rule.replySource == 'sheets' || rule.useGoogleSheets) {
        syncSession();
        return '📊 [Balasan dicari di Google Sheets]';
      }
      if (rule.replySource == 'webhook' || rule.useWebhook) {
        syncSession();
        return '🌐 [Pesan diproses via Server web]';
      }
      if (rule.replySource == 'chatgpt' || rule.replySource == 'gemini' || rule.useAiReply) {
        syncSession();
        return rule.replySource == 'chatgpt'
            ? '✨ [Balasan otomatis oleh ChatGPT]'
            : '✨ [Balasan otomatis oleh Gemini]';
      }
      syncSession();
      final parts = rule.allReplies
          .map((t) => applyTags(applyRegexGroups(t, groups), senderId: senderId, incomingMessage: cleanMsg))
          .where((t) => t.trim().isNotEmpty)
          .toList();
      if (parts.isEmpty) return null;
      if (rule.multiReplyMode == 'random' && parts.length > 1) {
        final pickIdx = DateTime.now().microsecondsSinceEpoch % parts.length;
        return parts[pickIdx];
      }
      return parts.join(multiReplySeparator);
    }

    String? evalList(List<KeywordReply> rules, String parentPath, bool includeWildcard) {
      final order = includeWildcard
          ? ['exact', 'similarity', 'pattern', 'regex', 'all']
          : ['exact', 'similarity', 'pattern', 'regex'];
      for (final mt in order) {
        for (final rule in rules) {
          final groups = matchRuleGroups(rule, mt);
          if (groups != null) {
            final nextPath = parentPath.isEmpty ? rule.id : '$parentPath/${rule.id}';
            final res = runRule(rule, nextPath, groups);
            if (res != null && res.trim().isNotEmpty) return res;
          }
        }
      }
      return null;
    }

    if (keywordReplies.isNotEmpty) {
      final activePath = _sessionRulePaths[senderKey] ?? '';
      if (activePath.isNotEmpty) {
        final activeSubs = findSubRulesForPath(activePath);
        if (activeSubs != null && activeSubs.isNotEmpty) {
          final subRes = evalList(activeSubs, activePath, true);
          if (subRes == '__MAONE_IGNORE__') return '';
          if (subRes != null && subRes.isNotEmpty) return subRes;
        }
      }
      final rootRes = evalList(keywordReplies, '', false);
      if (rootRes == '__MAONE_IGNORE__') return '';
      if (rootRes != null && rootRes.isNotEmpty) return rootRes;
    }

    // =========================================================================
    // FASE 2: Sesi Menu Aktif (Hanya jika TIDAK ADA kata kunci yang cocok)
    // =========================================================================
    if (currentParent != 'idle') {
      final currentProjectId = _sessionProjects[senderId] ?? 'default_main';
      final activeNodes = projectNodes[currentProjectId] ?? nodes;

      // 1. Perintah Keluar / Batal (x / batal / keluar / exit)
      if (normalizedMsg == 'x' || normalizedMsg == 'batal' || normalizedMsg == 'keluar' || normalizedMsg == 'exit') {
        _sessions[senderId] = 'idle';
        _sessionProjects.remove(senderId);
        return 'Anda telah keluar dari menu interaktif.';
      }

      // 2. Tombol 00 (Kembali ke Menu Utama)
      if (normalizedMsg == '00') {
        if (currentParent != 'parent') {
          _sessions[senderId] = 'parent';
          return renderMenu('parent', customNodes: activeNodes);
        } else {
          _sessions[senderId] = 'idle';
          _sessionProjects.remove(senderId);
          return 'Anda telah keluar dari menu interaktif.';
        }
      }

      // 3. Tombol 0 (Kembali ke Menu Sebelumnya jika di sub-menu, atau Tutup jika di Menu Utama)
      if (normalizedMsg == '0') {
        if (currentParent != 'parent') {
          final currentNode = activeNodes.firstWhere(
            (n) => n.id == currentParent,
            orElse: () => MenuNode(id: '', text: '', parentId: 'parent', type: 0),
          );
          final grandParent = currentNode.parentId.isEmpty ? 'parent' : currentNode.parentId;
          _sessions[senderId] = grandParent;
          return renderMenu(grandParent, customNodes: activeNodes);
        } else {
          _sessions[senderId] = 'idle';
          _sessionProjects.remove(senderId);
          return 'Anda telah keluar dari menu interaktif.';
        }
      }

      // 4. Ambil opsi di bawah parent saat ini
      final options = activeNodes.where((n) => n.parentId == currentParent && n.type == 2).toList();

      // Cek apakah user mengetik teks 'kembali' atau 'back'
      if (normalizedMsg == 'kembali' || normalizedMsg == 'back') {
        if (currentParent != 'parent') {
          final currentNode = activeNodes.firstWhere(
            (n) => n.id == currentParent,
            orElse: () => MenuNode(id: '', text: '', parentId: 'parent', type: 0),
          );
          final grandParent = currentNode.parentId.isEmpty ? 'parent' : currentNode.parentId;
          _sessions[senderId] = grandParent;
          return renderMenu(grandParent, customNodes: activeNodes);
        } else {
          _sessions[senderId] = 'idle';
          _sessionProjects.remove(senderId);
          return 'Anda telah keluar dari menu interaktif.';
        }
      }

      final int? numChoice = int.tryParse(normalizedMsg);
      MenuNode? matchedOption;
      if (numChoice != null && numChoice >= 1 && numChoice <= options.length) {
        matchedOption = options[numChoice - 1];
      } else {
        matchedOption = options.firstWhere(
          (opt) {
            final title = opt.text.replaceAll(RegExp(r'[?!.\n]'), '').toLowerCase().trim();
            return title == normalizedMsg || title.contains(normalizedMsg);
          },
          orElse: () => MenuNode(id: '', text: '', parentId: '', type: 0),
        );
        if (matchedOption.id.isEmpty) matchedOption = null;
      }

      if (matchedOption != null) {
        final selectedId = matchedOption.id;
        final subOptions = activeNodes.where((n) => n.parentId == selectedId && n.type == 2).toList();
        final subPrompt = activeNodes.firstWhere(
          (n) => n.parentId == selectedId && n.type == 1,
          orElse: () => MenuNode(id: '', text: '', parentId: '', type: 0),
        );

        if (subOptions.isNotEmpty) {
          // Masuk ke level submenu berikutnya
          _sessions[senderId] = selectedId;
          return renderMenu(selectedId, customNodes: activeNodes);
        } else if (subPrompt.id.isNotEmpty) {
          // Leaf response (detail info/harga) -> reset sesi persis WhatsAuto e == 1
          _sessions[senderId] = 'idle';
          _sessionProjects.remove(senderId);
          final renderedLeaf = applyTags(subPrompt.text.trim(), senderId: senderId, incomingMessage: cleanMsg);
          return renderedLeaf;
        } else {
          _sessions[senderId] = 'idle';
          _sessionProjects.remove(senderId);
          final renderedLeaf = applyTags(matchedOption.text.trim(), senderId: senderId, incomingMessage: cleanMsg);
          return renderedLeaf;
        }
      }

      // Jika input salah saat berada di dalam menu aktif
      return '⚠️ *Pilihan tidak ditemukan.*\nSilakan balas dengan *Nomor* opsi yang tertera:\n\n${renderMenu(currentParent, customNodes: activeNodes)}';
    }

    // B. Cek Balasan Google Spreadsheet (Katalog Harga / FAQ dari Lembar Kerja)
    if (isSheetEnabled && sheetItems.isNotEmpty) {
      String? wildcardReply;

      // 1. Exact Match di Sheet
      for (final item in sheetItems) {
        final rawKw = item.keyword.trim();
        if (rawKw == '*') {
          wildcardReply = item.reply;
          continue;
        }
        if (item.matchOption != 0) continue;

        final kwList = parseKeywordList(rawKw);
        if (kwList.any((kw) => kw != '*' && kw == normalizedMsg)) {
          final reply = applyTags(item.reply, senderId: senderId, incomingMessage: cleanMsg);
          if (reply.trim().isNotEmpty) return reply;
        }
      }

      // 2. Contains Match di Sheet
      for (final item in sheetItems) {
        final rawKw = item.keyword.trim();
        if (rawKw == '*') {
          wildcardReply = item.reply;
          continue;
        }
        if (item.matchOption != 1) continue;

        final kwList = parseKeywordList(rawKw);
        if (kwList.any((kw) => matchesContains(normalizedMsg, paddedMsg, kw))) {
          final reply = applyTags(item.reply, senderId: senderId, incomingMessage: cleanMsg);
          if (reply.trim().isNotEmpty) return reply;
        }
      }

      // 3. Fallback Wildcard (*) dari Sheet (balas semua jika tidak ada kata kunci spesifik yang cocok)
      if (wildcardReply != null && wildcardReply.trim().isNotEmpty) {
        final reply = applyTags(wildcardReply, senderId: senderId, incomingMessage: cleanMsg);
        if (reply.trim().isNotEmpty) return reply;
      }
    }

    // C. Wildcard Catch-All (*) dari Balasan Kata Kunci (Membalas SEMUA pesan yang masuk)
    if (settings.isKeywordReplyEnabled && keywordReplies.isNotEmpty) {
      final wildcardRule = keywordReplies.firstWhere(
        (r) => r.isEnabled && parseKeywordList(r.incomingKeywords).any((k) => k == '*'),
        orElse: () => KeywordReply(id: '', incomingKeywords: '', replyMessage: ''),
      );

      if (wildcardRule.id.isNotEmpty) {
        var reply = applyTags(wildcardRule.replyMessage, senderId: senderId, incomingMessage: cleanMsg);
        if (wildcardRule.useMenuReply) {
          _sessions[senderId] = 'parent';
          final menuText = renderMenu('parent');
          return (reply.trim().isEmpty || reply.trim() == 'Menu Balas') ? menuText : '$reply\n\n$menuText';
        }
        if (wildcardRule.useWebhook) {
          reply = '🌐 [Pesan diproses via Web Server]';
        }
        if (wildcardRule.useAiReply) {
          reply = '🤖 [Balasan otomatis oleh AI]';
        }
        _sessions[senderId] = 'idle';
        if (reply.trim().isNotEmpty) {
          return reply;
        }
      }
    }

    // D. Kata kunci umum pemanggil menu utama
    if (normalizedMsg == 'menu' || normalizedMsg == 'katalog' || normalizedMsg == 'pilihan' || normalizedMsg == 'bantuan') {
      _sessions[senderId] = 'parent';
      return renderMenu('parent');
    }

    // D2. Pesan Selamat Datang (Welcome Message) — jeda dinamis 1/5/12 bulan konsisten dengan service Android
    if (settings.welcomeMessageEnabled && settings.welcomeMessage.trim().isNotEmpty) {
      final cooldownDays = settings.welcomeCooldownDays > 0 ? settings.welcomeCooldownDays : 30;
      final prevWelcomed = _defaultRepliedTime[senderKey];
      final isFirstWelcome = prevChat == null && prevWelcomed == null;
      final isInactiveCooldown = prevChat != null && now.difference(prevChat).inDays >= cooldownDays;
      if (isFirstWelcome || isInactiveCooldown) {
        _defaultRepliedTime[senderKey] = now;
        return applyTags(settings.welcomeMessage, senderId: senderId, incomingMessage: cleanMsg);
      }
    }

    // E. Fallback AI Pintar: Jika Balasan AI aktif untuk konteks ini (Japri/Grup), alihkan otomatis ke AI!
    final effectiveIsGroup = isGroup || senderId.contains('@') || (senderId.contains(':') && !senderId.startsWith('+'));
    final canAiReply = settings.aiReplyEnabled && (effectiveIsGroup ? settings.aiReplyGroup : settings.aiReplyPersonal);
    if (canAiReply) {
      return '🤖 [Balasan otomatis oleh AI]';
    }

    // Pesan biasa di luar kata kunci/menu/sambutan/AI tidak dibalas
    return '';
  }

  String renderMenu(String parentId, {List<MenuNode>? customNodes}) {
    final activeNodes = customNodes ?? nodes;
    final promptNode = activeNodes.firstWhere(
      (n) => n.parentId == parentId && n.type == 1,
      orElse: () => MenuNode(id: '', text: '', parentId: '', type: 0),
    );

    final options = activeNodes.where((n) => n.parentId == parentId && n.type == 2).toList();

    final buffer = StringBuffer();

    if (promptNode.id.isNotEmpty) {
      buffer.writeln(promptNode.text.trim());
      buffer.writeln();
    } else if (parentId == 'parent') {
      buffer.writeln('Silakan pilih salah satu menu di bawah ini:');
      buffer.writeln();
    }

    for (int i = 0; i < options.length; i++) {
      final opt = options[i];
      final cleanTitle = opt.text.trim().replaceFirst(RegExp(r'^\d+\.\s*'), '');
      buffer.writeln('${i + 1}. $cleanTitle');
    }

    buffer.writeln();
    if (parentId != 'parent') {
      buffer.writeln('0. ↩️ Menu Sebelumnya');
      buffer.writeln('00. 🏠 Kembali ke Menu Utama');
      buffer.writeln('X. ❌ Tutup Menu');
    } else {
      buffer.writeln('0. ❌ Tutup Menu');
    }

    return buffer.toString().trim();
  }
}
