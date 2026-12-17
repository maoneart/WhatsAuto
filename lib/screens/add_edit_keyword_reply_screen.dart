import 'package:flutter/material.dart';
import '../models/keyword_reply.dart';
import '../widgets/autoresponder_rule_card.dart';
import 'sub_rules_screen.dart';

class AddEditKeywordReplyScreen extends StatefulWidget {
  final KeywordReply? existingRule;
  final bool isSubRule;
  final int ruleNumber;

  const AddEditKeywordReplyScreen({
    super.key,
    this.existingRule,
    this.isSubRule = false,
    this.ruleNumber = 1,
  });

  @override
  State<AddEditKeywordReplyScreen> createState() => _AddEditKeywordReplyScreenState();
}

class _AddEditKeywordReplyScreenState extends State<AddEditKeywordReplyScreen> {
  final TextEditingController _keywordController = TextEditingController();
  final List<TextEditingController> _replyControllers = [];
  int _activeReplyIndex = 0;

  String _matchType = 'exact'; // 'all', 'exact', 'contains', 'regex'
  String _replySource = 'text'; // 'text', 'ai', 'webhook'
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
          : (r.incomingKeywords.trim() == '*' ? 'all' : (r.isExactMatch ? 'exact' : 'contains'));
      _keywordController.text = _matchType == 'all' ? '' : r.incomingKeywords;

      if (r.useWebhook) {
        _replySource = 'webhook';
      } else if (r.useAiReply) {
        _replySource = 'ai';
      } else {
        _replySource = 'text';
      }

      final firstText = (r.replyMessage == 'Web Server' || r.replyMessage == 'Menu Balas') && _replySource != 'text'
          ? ''
          : r.replyMessage;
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
          content: Text('Tulis minimal 1 pesan balasan, atau pilih AI / Webhook!'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final primaryReply = _replySource == 'text'
        ? nonEmptyReplies.first
        : (_replySource == 'ai' ? 'Balasan AI' : 'Web Server');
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
      useAiReply: _replySource == 'ai',
      useWebhook: _replySource == 'webhook',
      extraReplies: extras,
      subRules: _subRules,
    );

    Navigator.of(context).pop(result);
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
                    // Dropdown Teks / AI / Webhook
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                        color: inputBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _replySource,
                          dropdownColor: isDark ? const Color(0xFF151E19) : Colors.white,
                          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AutoResponderPalette.accentGreen),
                          style: const TextStyle(
                            color: AutoResponderPalette.accentGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'text', child: Text('Teks')),
                            DropdownMenuItem(value: 'ai', child: Text('AI')),
                            DropdownMenuItem(value: 'webhook', child: Text('Webhook')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _replySource = v);
                          },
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
                      _replySource == 'ai'
                          ? '🤖 Balasan akan dibuat otomatis oleh AI (konfigurasi di tab Alat → Balasan AI).'
                          : '🌐 Pesan akan diteruskan ke Webhook Server dan balasannya dikirim ke WhatsApp.',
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

          const SizedBox(height: 12),

          // =================================================================
          // BAGIAN 3: Aturan Lanjutan (Cabang Sub-Menu langsung di aturan ini!)
          // =================================================================
          Material(
            color: cardBg,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: _openSubRulesEditor,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_tree_rounded,
                        color: AutoResponderPalette.accentGreen,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Aturan lanjutan (Cabang)',
                            style: TextStyle(
                              color: textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subRules.isEmpty
                                ? 'Opsional — tambahkan cabang menu setelah aturan ini membalas'
                                : '${_subRules.length} cabang aturan terhubung',
                            style: TextStyle(color: textSecondary, fontSize: 12.2),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${_subRules.length}',
                            style: const TextStyle(
                              color: AutoResponderPalette.accentGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: AutoResponderPalette.accentGreen,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
