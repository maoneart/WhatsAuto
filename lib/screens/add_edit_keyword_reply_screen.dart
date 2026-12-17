import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/keyword_reply.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';
import 'rule_who_screen.dart';
import 'sub_rules_screen.dart';

class AddEditKeywordReplyScreen extends StatefulWidget {
  final KeywordReply? existingRule;
  final bool isSubRule;
  final int ruleNumber;
  final ValueChanged<KeywordReply>? onDuplicate;
  final VoidCallback? onDelete;

  const AddEditKeywordReplyScreen({
    super.key,
    this.existingRule,
    this.isSubRule = false,
    this.ruleNumber = 1,
    this.onDuplicate,
    this.onDelete,
  });

  @override
  State<AddEditKeywordReplyScreen> createState() => _AddEditKeywordReplyScreenState();
}

class _AddEditKeywordReplyScreenState extends State<AddEditKeywordReplyScreen> {
  final TextEditingController _keywordController = TextEditingController();
  final List<TextEditingController> _replyControllers = [];
  int _activeReplyIndex = 0;

  String _matchType = 'exact'; // 'all', 'exact', 'similarity', 'pattern', 'regex'
  String _replySource = 'text'; // 'text', 'chatgpt', 'gemini', 'sheets', 'webhook', 'ignore'
  String _targetScope = 'all'; // 'all', 'individual', 'group'
  List<String> _specificContacts = [];
  List<String> _ignoredContacts = [];
  bool _scheduleEnabled = false;
  String _scheduleStart = '08:00';
  String _scheduleEnd = '17:00';
  int _delaySeconds = 0;
  int _cooldownMinutes = 0;
  late List<KeywordReply> _subRules;
  late String _ruleId;

  @override
  void initState() {
    super.initState();
    final r = widget.existingRule;
    _ruleId = r?.id ?? DateTime.now().millisecondsSinceEpoch.toString();
    _subRules = r != null ? List<KeywordReply>.from(r.subRules) : [];

    if (r != null) {
      _matchType = r.matchType.isNotEmpty
          ? r.matchType
          : (r.incomingKeywords.trim() == '*' ? 'all' : (r.isExactMatch ? 'exact' : 'pattern'));
      _keywordController.text = _matchType == 'all' ? '' : r.incomingKeywords;

      _replySource = r.replySource.isNotEmpty
          ? r.replySource
          : (r.useWebhook
              ? 'webhook'
              : (r.useGoogleSheets ? 'sheets' : (r.useAiReply ? 'gemini' : 'text')));
      _targetScope = r.targetScope;
      _specificContacts = List<String>.from(r.specificContacts);
      _ignoredContacts = List<String>.from(r.ignoredContacts);
      _scheduleEnabled = r.scheduleEnabled;
      _scheduleStart = r.scheduleStart;
      _scheduleEnd = r.scheduleEnd;
      _delaySeconds = r.delaySeconds;
      _cooldownMinutes = r.cooldownMinutes;

      final firstText = _replySource != 'text' ? '' : r.replyMessage;
      _replyControllers.add(TextEditingController(text: firstText));
      for (final extra in r.extraReplies) {
        _replyControllers.add(TextEditingController(text: extra));
      }
    } else {
      _replyControllers.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _keywordController.dispose();
    for (final c in _replyControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addExtraReplyField() {
    setState(() {
      _replyControllers.add(TextEditingController());
      _activeReplyIndex = _replyControllers.length - 1;
    });
  }

  void _removeExtraReplyField(int index) {
    if (_replyControllers.length <= 1) return;
    setState(() {
      _replyControllers[index].dispose();
      _replyControllers.removeAt(index);
      if (_activeReplyIndex >= _replyControllers.length) {
        _activeReplyIndex = _replyControllers.length - 1;
      }
    });
  }

  void _insertTag(String tag) {
    final idx = _activeReplyIndex.clamp(0, _replyControllers.length - 1);
    final ctrl = _replyControllers[idx];
    final text = ctrl.text;
    final sel = ctrl.selection;
    if (sel.start >= 0 && sel.end >= 0) {
      final newText = text.replaceRange(sel.start, sel.end, tag);
      ctrl.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: sel.start + tag.length),
      );
    } else {
      ctrl.text = text.isEmpty ? tag : '$text $tag';
      ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
    }
    setState(() {});
  }

  String _matchTypeShortLabel(String mt) {
    switch (mt) {
      case 'similarity':
        return 'Kemiripan';
      case 'pattern':
      case 'contains':
        return 'Pola';
      case 'regex':
        return 'RegEx';
      default:
        return 'Persis';
    }
  }

  String _matchTypeDescription(String mt) {
    switch (mt) {
      case 'all':
        return 'Cocok dengan semua pesan masuk apa pun (kecuali sudah cocok dengan aturan lebih spesifik).';
      case 'similarity':
        return 'Juga mengenali salah ketik (typo) dan susunan kata lain dengan panjang serupa.';
      case 'pattern':
      case 'contains':
        return 'Gunakan * untuk teks apa pun: *halo* cocok dengan setiap pesan yang berisi halo.';
      case 'regex':
        return 'Untuk ahli: tulis ekspresi reguler (RegEx) & gunakan \$1, \$2 di balasan untuk menangkap grup.';
      default:
        return 'Pesan persis sama dengan teks ini. Huruf besar, aksen, dan spasi berlebih tidak berpengaruh.';
    }
  }

  Future<void> _openMatchTypeSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentMt = _matchType == 'contains' ? 'pattern' : _matchType;
    final options = [
      {
        'value': 'exact',
        'symbol': '=',
        'title': 'Pencocokan sama persis',
        'desc': 'Pesan persis sama dengan teks ini. Huruf besar, aksen, dan spasi berlebih tidak berpengaruh.',
      },
      {
        'value': 'similarity',
        'symbol': '≈',
        'title': 'Pencocokan kemiripan',
        'desc': 'Juga mengenali salah ketik dan susunan kata lain dengan panjang serupa.',
      },
      {
        'value': 'pattern',
        'symbol': '*',
        'title': 'Pencocokan pola',
        'desc': 'Gunakan * untuk teks apa pun: *halo* cocok dengan setiap pesan yang berisi halo.',
      },
      {
        'value': 'regex',
        'symbol': '</>',
        'title': 'Pencocokan pola ahli (RegEx)',
        'desc': 'Untuk ahli: tulis ekspresi reguler. Mendukung capturing group \$1, \$2 di balasan.',
      },
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF232625) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Bagaimana teks harus cocok?',
                style: TextStyle(
                  color: isDark ? Colors.white : const Color(0xFF111815),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              ...options.map((opt) {
                final val = opt['value']!;
                final selected = currentMt == val;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => Navigator.pop(ctx, val),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: selected
                            ? (isDark ? const Color(0xFF15291E) : const Color(0xFFE7F7ED))
                            : (isDark ? const Color(0xFF1A1E1C) : const Color(0xFFF4F7F5)),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected
                              ? AutoResponderPalette.accentGreen
                              : (isDark ? Colors.white10 : Colors.black12),
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E3328) : const Color(0xFFDDF2E5),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              opt['symbol']!,
                              style: const TextStyle(
                                color: AutoResponderPalette.accentGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt['title']!,
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF111815),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  opt['desc']!,
                                  style: TextStyle(
                                    color: isDark ? Colors.white60 : Colors.black54,
                                    fontSize: 12.2,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(width: 8),
                            const Icon(Icons.check_rounded, color: AutoResponderPalette.accentGreen),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );

    if (picked != null) {
      setState(() => _matchType = picked);
    }
  }

  Future<void> _openTagPickerSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const tags = [
      {'tag': '{{nama}}', 'label': 'Nama Pengirim', 'ex': 'Budi Santoso'},
      {'tag': '%name%', 'label': 'Nama Pengirim (Format AutoResponder)', 'ex': 'Budi Santoso'},
      {'tag': '{{jam}}', 'label': 'Jam Sekarang', 'ex': '14:30'},
      {'tag': '{{tanggal}}', 'label': 'Tanggal Hari Ini', 'ex': '17-12-2026'},
      {'tag': '{{hari}}', 'label': 'Nama Hari', 'ex': 'Kamis'},
      {'tag': '{{pesan}}', 'label': 'Isi Pesan Masuk', 'ex': 'Halo kak'},
    ];

    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF18201C) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Sisipkan Variabel Dinamis',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF111815),
                fontSize: 16.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ...tags.map(
              (t) => ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text(
                  t['label']!,
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF111815),
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  'Contoh: ${t['ex']}',
                  style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 12),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    t['tag']!,
                    style: const TextStyle(
                      color: AutoResponderPalette.accentGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                onTap: () => Navigator.pop(ctx, t['tag']),
              ),
            ),
          ],
        ),
      ),
    );

    if (chosen != null) {
      _insertTag(chosen);
    }
  }

  Future<void> _openSubRulesEditor() async {
    final tempRule = KeywordReply(
      id: _ruleId,
      incomingKeywords: _matchType == 'all' ? '*' : _keywordController.text.trim(),
      replyMessage: _replyControllers.first.text.trim(),
      matchType: _matchType,
      isExactMatch: _matchType == 'exact',
      subRules: _subRules,
    );
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubRulesScreen(
          parentRule: tempRule,
          breadcrumb: [
            'Aturan',
            tempRule.incomingKeywords.isEmpty ? 'Aturan ${widget.ruleNumber}' : tempRule.incomingKeywords,
          ],
        ),
      ),
    );
    setState(() {
      _subRules = List<KeywordReply>.from(tempRule.subRules);
    });
  }

  String _replySourceLabel(String src) {
    switch (src) {
      case 'chatgpt':
        return 'ChatGPT';
      case 'gemini':
        return 'Gemini';
      case 'sheets':
        return 'Google Sheets';
      case 'webhook':
        return 'Server web';
      case 'ignore':
        return 'Jangan balas';
      default:
        return 'Teks';
    }
  }

  String _replySourceNotice(String src) {
    switch (src) {
      case 'chatgpt':
        return '✨ ChatGPT / 9Router akan menulis balasan otomatis sesuai instruksi AI di tab Alat → Balasan AI.';
      case 'gemini':
        return '✨ Gemini akan menulis balasan otomatis sesuai instruksi AI di tab Alat → Balasan AI.';
      case 'sheets':
        return '📊 Pesan masuk akan dicocokkan dengan data Google Sheets (konfigurasi di tab Alat → Google Sheets).';
      case 'webhook':
        return '🌐 Pesan masuk akan dikirim ke Server web / Webhook dan balasannya langsung diteruskan ke WhatsApp.';
      case 'ignore':
        return '🚫 Bot tidak akan membalas pesan ini, dan aturan lain di bawahnya dalam daftar juga dilewati.';
      default:
        return '';
    }
  }

  Future<void> _openReplySourceSheet() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = [
      {
        'value': 'text',
        'icon': Icons.notes_rounded,
        'title': 'Teks',
        'desc': 'Mengirim teks yang Anda tulis.',
      },
      {
        'value': 'chatgpt',
        'icon': Icons.auto_awesome_rounded,
        'title': 'ChatGPT',
        'desc': 'ChatGPT / 9Router menulis balasan sesuai instruksi Anda.',
      },
      {
        'value': 'gemini',
        'icon': Icons.auto_awesome_rounded,
        'title': 'Gemini',
        'desc': 'Gemini menulis balasan sesuai instruksi Anda.',
      },
      {
        'value': 'sheets',
        'icon': Icons.grid_on_rounded,
        'title': 'Google Sheets',
        'desc': 'Mencari pesan masuk di Google Sheet Anda dan membalas dengan nilai sel yang cocok.',
      },
      {
        'value': 'webhook',
        'icon': Icons.language_rounded,
        'title': 'Server web',
        'desc': 'Server Anda menerima pesan dan mengembalikan balasan.',
      },
      {
        'value': 'ignore',
        'icon': Icons.block_rounded,
        'title': 'Jangan balas',
        'desc': 'Tidak mengirim apa pun. Aturan di bawahnya dalam daftar juga tidak membalas pesan ini.',
      },
    ];

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF232625) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Apa balasannya?',
                  style: TextStyle(
                    color: isDark ? Colors.white : const Color(0xFF111815),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                ...options.map((opt) {
                  final val = opt['value'] as String;
                  final icon = opt['icon'] as IconData;
                  final selected = _replySource == val;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      onTap: () => Navigator.pop(ctx, val),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected
                              ? (isDark ? const Color(0xFF15291E) : const Color(0xFFE7F7ED))
                              : (isDark ? const Color(0xFF1A1E1C) : const Color(0xFFF4F7F5)),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? AutoResponderPalette.accentGreen
                                : (isDark ? Colors.white10 : Colors.black12),
                            width: selected ? 1.6 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1E3328) : const Color(0xFFDDF2E5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                icon,
                                color: AutoResponderPalette.accentGreen,
                                size: 21,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    opt['title'] as String,
                                    style: TextStyle(
                                      color: isDark ? Colors.white : const Color(0xFF111815),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    opt['desc'] as String,
                                    style: TextStyle(
                                      color: isDark ? Colors.white60 : Colors.black54,
                                      fontSize: 12.2,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selected) ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.check_rounded, color: AutoResponderPalette.accentGreen),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null) {
      setState(() => _replySource = picked);
    }
  }

  void _saveRule() {
    final keywords = _matchType == 'all' ? '*' : _keywordController.text.trim();
    if (keywords.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Teks pesan diterima tidak boleh kosong!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final nonEmptyReplies = _replyControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (_replySource == 'text' && nonEmptyReplies.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tulis minimal 1 pesan balasan, atau pilih jenis balasan lain!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final primaryReply = _replySource == 'text'
        ? nonEmptyReplies.first
        : _replySourceLabel(_replySource);
    final extras = _replySource == 'text' && nonEmptyReplies.length > 1
        ? nonEmptyReplies.sublist(1)
        : <String>[];

    final result = KeywordReply(
      id: _ruleId,
      incomingKeywords: keywords,
      replyMessage: primaryReply,
      isExactMatch: _matchType == 'exact',
      matchType: _matchType,
      isEnabled: widget.existingRule?.isEnabled ?? true,
      useMenuReply: false,
      useAiReply: _replySource == 'chatgpt' || _replySource == 'gemini',
      useWebhook: _replySource == 'webhook',
      useGoogleSheets: _replySource == 'sheets',
      replySource: _replySource,
      targetScope: _targetScope,
      specificContacts: List<String>.from(_specificContacts),
      ignoredContacts: List<String>.from(_ignoredContacts),
      scheduleEnabled: _scheduleEnabled,
      scheduleStart: _scheduleStart,
      scheduleEnd: _scheduleEnd,
      delaySeconds: _delaySeconds,
      cooldownMinutes: _cooldownMinutes,
      extraReplies: extras,
      subRules: _subRules,
    );

    Navigator.of(context).pop(result);
  }

  String _scopeLabel(String s) {
    final base = s == 'individual' ? 'Individu' : (s == 'group' ? 'Grup' : 'Semua orang');
    if (_specificContacts.isNotEmpty || _ignoredContacts.isNotEmpty) {
      return '$base (${_specificContacts.length}/${_ignoredContacts.length})';
    }
    return base;
  }

  String _delayLabel(int sec) => sec <= 0 ? 'Nonaktif' : '$sec detik';

  String _cooldownLabel(int mins) {
    if (mins <= 0) return 'Nonaktif';
    if (mins >= 43200) return '${mins ~/ 43200} bulan';
    if (mins >= 1440) return '${mins ~/ 1440} hari';
    if (mins >= 60) return '${mins ~/ 60} jam';
    return '$mins menit';
  }

  String _subRulesPreview() {
    if (_subRules.isEmpty) return 'Nonaktif';
    final labels = _subRules
        .take(3)
        .map((r) => r.incomingKeywords.trim().isEmpty ? '*' : r.incomingKeywords.trim())
        .toList();
    final suffix = _subRules.length > 3 ? ' +${_subRules.length - 3}' : '';
    return '${labels.join(' · ')}$suffix';
  }

  Future<void> _pickScope() async {
    final res = await Navigator.of(context).push<RuleWhoResult>(
      MaterialPageRoute(
        builder: (_) => RuleWhoScreen(
          ruleTitle: widget.existingRule != null ? 'Aturan ${widget.ruleNumber}' : 'Aturan Baru',
          initialScope: _targetScope,
          initialSpecific: _specificContacts,
          initialIgnored: _ignoredContacts,
        ),
      ),
    );
    if (res != null) {
      setState(() {
        _targetScope = res.targetScope;
        _specificContacts = res.specificContacts;
        _ignoredContacts = res.ignoredContacts;
      });
    }
  }

  TimeOfDay _parseTod(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '8') ?? 8;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _fmtTod(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickSchedule() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    bool enabled = _scheduleEnabled;
    String start = _scheduleStart;
    String end = _scheduleEnd;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF232625) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.black26,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kapan aturan aktif?',
                      style: TextStyle(
                        color: isDark ? Colors.white : const Color(0xFF111815),
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  CupertinoSwitch(
                    value: enabled,
                    activeTrackColor: AutoResponderPalette.accentGreen,
                    onChanged: (v) => setModalState(() => enabled = v),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                enabled ? 'Hanya aktif pada jam yang ditentukan.' : 'Selalu aktif 24 jam.',
                style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 12.5),
              ),
              if (enabled) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: _parseTod(start));
                          if (t != null) setModalState(() => start = _fmtTod(t));
                        },
                        child: Text('Mulai: $start', style: const TextStyle(color: AutoResponderPalette.accentGreen)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final t = await showTimePicker(context: ctx, initialTime: _parseTod(end));
                          if (t != null) setModalState(() => end = _fmtTod(t));
                        },
                        child: Text('Selesai: $end', style: const TextStyle(color: AutoResponderPalette.accentGreen)),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _scheduleEnabled = enabled;
                      _scheduleStart = start;
                      _scheduleEnd = end;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AutoResponderPalette.accentGreen,
                    foregroundColor: const Color(0xFF062112),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Terapkan', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDelay() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const presets = [0, 2, 5, 10, 15, 30, 60];
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF232625) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Penundaan balasan',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF111815),
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ...presets.map((sec) => ListTile(
                  dense: true,
                  title: Text(
                    _delayLabel(sec),
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF111815),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: _delaySeconds == sec
                      ? const Icon(Icons.check_rounded, color: AutoResponderPalette.accentGreen)
                      : null,
                  onTap: () => Navigator.pop(ctx, sec),
                )),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _delaySeconds = picked);
  }

  Future<void> _pickCooldown() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const presets = [0, 5, 15, 60, 1440, 10080, 43200];
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF232625) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Jeda setelah membalas (per pengirim)',
              style: TextStyle(
                color: isDark ? Colors.white : const Color(0xFF111815),
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            ...presets.map((m) => ListTile(
                  dense: true,
                  title: Text(
                    _cooldownLabel(m),
                    style: TextStyle(
                      color: isDark ? Colors.white : const Color(0xFF111815),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  trailing: _cooldownMinutes == m
                      ? const Icon(Icons.check_rounded, color: AutoResponderPalette.accentGreen)
                      : null,
                  onTap: () => Navigator.pop(ctx, m),
                )),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _cooldownMinutes = picked);
  }

  void _handleDuplicate() {
    if (widget.onDuplicate == null) return;
    final nonEmptyReplies = _replyControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
    final clone = KeywordReply(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      incomingKeywords: _matchType == 'all' ? '*' : _keywordController.text.trim(),
      replyMessage: _replySource == 'text'
          ? (nonEmptyReplies.isNotEmpty ? nonEmptyReplies.first : '')
          : _replySourceLabel(_replySource),
      isExactMatch: _matchType == 'exact',
      matchType: _matchType,
      isEnabled: true,
      useAiReply: _replySource == 'chatgpt' || _replySource == 'gemini',
      useWebhook: _replySource == 'webhook',
      useGoogleSheets: _replySource == 'sheets',
      replySource: _replySource,
      targetScope: _targetScope,
      specificContacts: List<String>.from(_specificContacts),
      ignoredContacts: List<String>.from(_ignoredContacts),
      scheduleEnabled: _scheduleEnabled,
      scheduleStart: _scheduleStart,
      scheduleEnd: _scheduleEnd,
      delaySeconds: _delaySeconds,
      cooldownMinutes: _cooldownMinutes,
      extraReplies: _replySource == 'text' && nonEmptyReplies.length > 1
          ? nonEmptyReplies.sublist(1)
          : <String>[],
      subRules: List<KeywordReply>.from(_subRules),
    );
    widget.onDuplicate!(clone);
    Navigator.of(context).pop();
  }

  Future<void> _handleDelete() async {
    if (widget.onDelete == null) return;
    final ok = await GlassmorphismModal.showConfirmModal(
      context: context,
      title: 'Hapus Aturan?',
      message: 'Aturan ini beserta semua aturan lanjutannya akan dihapus permanen.',
      confirmText: 'Hapus',
      confirmColor: IosPalette.iosRed,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      widget.onDelete!();
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final cardBg = isDark ? const Color(0xFF040706) : Colors.white;
    final inputBg = isDark ? const Color(0xFF111815) : const Color(0xFFF3F6F4);
    final borderColor = isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight;
    final textPrimary = isDark ? Colors.white : const Color(0xFF111815);
    final textSecondary = isDark ? Colors.white60 : Colors.black54;

    return Scaffold(
      backgroundColor: headerColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.existingRule != null ? 'Aturan ${widget.ruleNumber}' : 'Aturan Baru',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ElevatedButton(
                onPressed: _saveRule,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AutoResponderPalette.accentGreen,
                  foregroundColor: const Color(0xFF062112),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                ),
                child: const Text(
                  'Simpan',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 32),
        children: [
          // =================================================================
          // BAGIAN 1: Saat saya menerima (Persis Screenshot 2 & 4)
          // =================================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _stepBadge('1'),
                    const SizedBox(width: 10),
                    Text(
                      'Saat saya menerima',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Segmented Tab: Semua pesan | Teks tertentu
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: inputBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _segmentButton(
                          label: 'Semua pesan',
                          selected: _matchType == 'all',
                          isDark: isDark,
                          onTap: () => setState(() => _matchType = 'all'),
                        ),
                      ),
                      Expanded(
                        child: _segmentButton(
                          label: 'Teks tertentu',
                          selected: _matchType != 'all',
                          isDark: isDark,
                          onTap: () {
                            if (_matchType == 'all') {
                              setState(() => _matchType = 'exact');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                if (_matchType != 'all') ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _keywordController,
                            style: TextStyle(color: textPrimary, fontSize: 15.5, fontWeight: FontWeight.w600),
                            decoration: InputDecoration(
                              hintText: widget.isSubRule ? 'Contoh: 1 atau 2' : 'Contoh: !laporan, !hi, harga',
                              hintStyle: TextStyle(color: textSecondary, fontWeight: FontWeight.normal),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _openMatchTypeSheet,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AutoResponderPalette.accentGreen.withOpacity(0.35)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _matchTypeShortLabel(_matchType),
                                  style: const TextStyle(
                                    color: AutoResponderPalette.accentGreen,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: AutoResponderPalette.accentGreen,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 10),
                Text(
                  _matchTypeDescription(_matchType),
                  style: TextStyle(color: textSecondary, fontSize: 12.2, height: 1.35),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // =================================================================
          // BAGIAN 2: Balas dengan (Multi-Balasan tak terhingga, persis Screenshot 4)
          // =================================================================
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _stepBadge('2'),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Balas dengan',
                        style: TextStyle(
                          color: textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    // Pill tombol "Teks v" membuka Bottom Sheet "Apa balasannya?" persis Screenshot 5
                    InkWell(
                      onTap: _openReplySourceSheet,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: inputBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _replySourceLabel(_replySource),
                              style: const TextStyle(
                                color: AutoResponderPalette.accentGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: AutoResponderPalette.accentGreen,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                if (_replySource != 'text')
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Text(
                      _replySourceNotice(_replySource),
                      style: TextStyle(color: textSecondary, fontSize: 13.5, height: 1.4),
                    ),
                  )
                else ...[
                  // Daftar kotak balasan (1, 2, 3, ..., tak terhingga!)
                  for (int i = 0; i < _replyControllers.length; i++) ...[
                    Container(
                      margin: EdgeInsets.only(bottom: i == _replyControllers.length - 1 ? 0 : 10),
                      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _activeReplyIndex == i
                              ? AutoResponderPalette.accentGreen.withOpacity(0.55)
                              : borderColor,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_replyControllers.length > 1)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Chat Balasan #${i + 1}',
                                  style: const TextStyle(
                                    color: AutoResponderPalette.accentGreen,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (i > 0)
                                  InkWell(
                                    onTap: () => _removeExtraReplyField(i),
                                    child: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                                  ),
                              ],
                            ),
                          TextField(
                            controller: _replyControllers[i],
                            onTap: () => setState(() => _activeReplyIndex = i),
                            maxLines: 5,
                            minLines: 3,
                            style: TextStyle(color: textPrimary, fontSize: 14.5, height: 1.4),
                            decoration: InputDecoration(
                              hintText: i == 0
                                  ? 'Tulis balasan pertama...\nGunakan {{nama}} untuk nama pengirim.'
                                  : 'Tulis chat balasan ke-${i + 1} (terkirim terpisah)...',
                              hintStyle: TextStyle(color: textSecondary, fontSize: 13.5),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // Toolbar bawah persis Screenshot 4: {} Nama, tanggal...  |  + Tambah balasan
                  Row(
                    children: [
                      InkWell(
                        onTap: _openTagPickerSheet,
                        borderRadius: BorderRadius.circular(10),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '{}',
                                style: TextStyle(
                                  color: AutoResponderPalette.accentGreen,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Nama, tanggal...',
                                style: TextStyle(
                                  color: AutoResponderPalette.accentGreen,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        onTap: _addExtraReplyField,
                        borderRadius: BorderRadius.circular(10),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_rounded, color: AutoResponderPalette.accentGreen, size: 19),
                              SizedBox(width: 4),
                              Text(
                                'Tambah balasan',
                                style: TextStyle(
                                  color: AutoResponderPalette.accentGreen,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 18),

          // =================================================================
          // BAGIAN 3: Hanya jika · Pilihan (Persis Screenshot 6 AutoResponder)
          // =================================================================
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
            child: Row(
              children: [
                const Text(
                  'Hanya jika',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Pilihan',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.72),
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),

          Container(
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                _conditionRow(
                  icon: Icons.groups_outlined,
                  label: 'Siapa',
                  value: _scopeLabel(_targetScope),
                  onTap: _pickScope,
                ),
                _conditionDivider(),
                _conditionRow(
                  icon: Icons.schedule_rounded,
                  label: 'Kapan',
                  value: _scheduleEnabled ? '$_scheduleStart – $_scheduleEnd' : 'Selalu',
                  onTap: _pickSchedule,
                ),
                _conditionDivider(),
                _conditionRow(
                  icon: Icons.hourglass_empty_rounded,
                  label: 'Penundaan',
                  value: _delayLabel(_delaySeconds),
                  onTap: _pickDelay,
                ),
                _conditionDivider(),
                _conditionRow(
                  icon: Icons.pause_circle_outline_rounded,
                  label: 'Jeda setelah membalas',
                  value: _cooldownLabel(_cooldownMinutes),
                  onTap: _pickCooldown,
                ),
                _conditionDivider(),
                _conditionRow(
                  icon: Icons.subdirectory_arrow_right_rounded,
                  label: 'Aturan lanjutan',
                  value: _subRulesPreview(),
                  highlightValue: _subRules.isNotEmpty,
                  onTap: _openSubRulesEditor,
                ),
              ],
            ),
          ),

          if (widget.existingRule != null && (widget.onDuplicate != null || widget.onDelete != null)) ...[
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                if (widget.onDuplicate != null)
                  TextButton.icon(
                    onPressed: _handleDuplicate,
                    icon: const Icon(Icons.copy_rounded, color: Colors.white70, size: 18),
                    label: const Text(
                      'Duplikat aturan',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ),
                if (widget.onDelete != null)
                  TextButton.icon(
                    onPressed: _handleDelete,
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70, size: 18),
                    label: const Text(
                      'Hapus aturan',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _conditionDivider() => Divider(height: 1, indent: 16, endIndent: 16, color: Colors.white.withOpacity(0.10));

  Widget _conditionRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool highlightValue = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 21),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: highlightValue ? AutoResponderPalette.accentGreen : Colors.white.withOpacity(0.85),
                fontSize: 13.5,
                fontWeight: highlightValue ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: Colors.white.withOpacity(0.75), size: 20),
          ],
        ),
      ),
    );
  }

  Widget _stepBadge(String numText) {
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AutoResponderPalette.accentGreen,
        shape: BoxShape.circle,
      ),
      child: Text(
        numText,
        style: const TextStyle(
          color: Color(0xFF062112),
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
  }

  Widget _segmentButton({
    required String label,
    required bool selected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF0E4A31) : AutoResponderPalette.headerLight)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? Colors.white
                : (isDark ? Colors.white60 : Colors.black54),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
