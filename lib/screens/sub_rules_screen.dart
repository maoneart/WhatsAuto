import 'package:flutter/material.dart';
import '../models/keyword_reply.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';
import 'add_edit_keyword_reply_screen.dart';

class _FlatRuleNode {
  final KeywordReply rule;
  final String path;
  final int depth;
  final int number;

  _FlatRuleNode({
    required this.rule,
    required this.path,
    required this.depth,
    required this.number,
  });
}

class SubRulesScreen extends StatefulWidget {
  final KeywordReply parentRule;
  final List<String> breadcrumb;
  final KeywordReply? liveRootRule;

  const SubRulesScreen({
    super.key,
    required this.parentRule,
    required this.breadcrumb,
    this.liveRootRule,
  });

  @override
  State<SubRulesScreen> createState() => _SubRulesScreenState();
}

class _SubRulesScreenState extends State<SubRulesScreen> {
  late List<KeywordReply> _subRules;
  String? _jumpToRulePath;
  int _activeTab = 0; // 0: Aturan lanjutan, 1: Loncat ke aturan
  List<_FlatRuleNode> _allFlatRules = [];

  @override
  void initState() {
    super.initState();
    _subRules = List<KeywordReply>.from(widget.parentRule.subRules);
    _jumpToRulePath = widget.parentRule.jumpToRulePath;
    if (_jumpToRulePath != null && _jumpToRulePath!.isNotEmpty && _subRules.isEmpty) {
      _activeTab = 1;
    }
    _loadAllRulesTree();
  }

  Future<void> _loadAllRulesTree() async {
    final roots = await StorageService.loadKeywordReplies();
    // Gabungkan aturan yang sedang diedit (belum disimpan ke storage) agar langsung muncul & bisa dipilih
    final liveRoot = widget.liveRootRule ?? widget.parentRule;
    final mergedRoots = List<KeywordReply>.from(roots);
    final existingIdx = mergedRoots.indexWhere((r) => r.id == liveRoot.id);
    if (existingIdx >= 0) {
      mergedRoots[existingIdx] = liveRoot;
    } else {
      mergedRoots.add(liveRoot);
    }

    final flat = <_FlatRuleNode>[];
    int counter = 0;

    void walk(List<KeywordReply> list, String parentPath, int depth) {
      for (final r in list) {
        counter++;
        final path = parentPath.isEmpty ? r.id : '$parentPath/${r.id}';
        flat.add(_FlatRuleNode(rule: r, path: path, depth: depth, number: counter));
        if (r.subRules.isNotEmpty) {
          walk(r.subRules, path, depth + 1);
        }
      }
    }

    walk(mergedRoots, '', 0);
    if (!mounted) return;
    setState(() => _allFlatRules = flat);
  }

  String _selectedJumpLabel() {
    if (_jumpToRulePath == null || _jumpToRulePath!.isEmpty) return 'Pilih aturan';
    final match = _allFlatRules.where((n) => n.path == _jumpToRulePath).toList();
    if (match.isNotEmpty) {
      final r = match.first.rule;
      final kw = r.matchType == 'all' || r.incomingKeywords.trim() == '*'
          ? 'Semua pesan'
          : r.incomingKeywords.trim();
      return 'Aturan ${match.first.number} · $kw';
    }
    return 'Aturan terpilih';
  }

  Future<void> _openJumpPickerDialog() async {
    await _loadAllRulesTree();
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String query = '';

    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? _allFlatRules
                : _allFlatRules.where((n) {
                    return n.rule.incomingKeywords.toLowerCase().contains(q) ||
                        n.rule.replyMessage.toLowerCase().contains(q) ||
                        'aturan ${n.number}'.contains(q) ||
                        n.rule.id.toLowerCase().contains(q);
                  }).toList();

            return Dialog(
              backgroundColor: isDark ? const Color(0xFF282B2A) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.72),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Loncat ke aturan',
                        style: TextStyle(
                          color: isDark ? Colors.white : const Color(0xFF111815),
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        onChanged: (v) => setDialogState(() => query = v),
                        style: TextStyle(color: isDark ? Colors.white : const Color(0xFF111815), fontSize: 14.5),
                        decoration: InputDecoration(
                          hintText: 'Teks atau ID',
                          hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
                          prefixIcon: Icon(Icons.search_rounded, color: isDark ? Colors.white54 : Colors.black45),
                          contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: isDark ? Colors.white24 : Colors.black26),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AutoResponderPalette.accentGreen, width: 1.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  'Belum ada aturan lain yang tersimpan.',
                                  style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13.5),
                                ),
                              )
                            : ListView.builder(
                                itemCount: filtered.length,
                                itemBuilder: (_, i) {
                                  final node = filtered[i];
                                  final isSelf = node.rule.id == widget.parentRule.id;
                                  final isSelected = node.path == _jumpToRulePath;
                                  final kw = node.rule.matchType == 'all' || node.rule.incomingKeywords.trim() == '*'
                                      ? 'Semua pesan'
                                      : node.rule.incomingKeywords.trim();
                                  final replySnippet = node.rule.replyMessage.replaceAll('\n', ' ').trim();

                                  return InkWell(
                                    onTap: isSelf ? null : () => Navigator.pop(ctx, node.path),
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      padding: EdgeInsets.fromLTRB(
                                        8.0 + (node.depth * 18.0).clamp(0.0, 72.0),
                                        10,
                                        8,
                                        10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSelected
                                            ? AutoResponderPalette.accentGreen.withOpacity(0.12)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  kw,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: isSelf
                                                        ? (isDark ? Colors.white38 : Colors.black38)
                                                        : (isDark ? Colors.white : const Color(0xFF111815)),
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 14.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Aturan ${node.number} · $replySnippet',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: isDark ? Colors.white54 : Colors.black54,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (isSelf)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                'Aturan ini',
                                                style: TextStyle(
                                                  color: AutoResponderPalette.accentGreen,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text(
                            'BATAL',
                            style: TextStyle(
                              color: AutoResponderPalette.accentGreen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null) {
      setState(() {
        _jumpToRulePath = picked;
        widget.parentRule.jumpToRulePath = picked;
      });
    }
  }

  Future<void> _addSubRule() async {
    final created = await Navigator.of(context).push<KeywordReply>(
      MaterialPageRoute(
        builder: (_) => AddEditKeywordReplyScreen(
          isSubRule: true,
          ruleNumber: _subRules.length + 1,
        ),
      ),
    );
    if (created != null) {
      setState(() {
        _subRules.add(created);
        widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
      });
      await _loadAllRulesTree();
    }
  }

  Future<void> _editSubRule(int index) async {
    final updated = await Navigator.of(context).push<KeywordReply>(
      MaterialPageRoute(
        builder: (_) => AddEditKeywordReplyScreen(
          existingRule: _subRules[index],
          isSubRule: true,
          ruleNumber: index + 1,
          onDuplicate: (clone) {
            setState(() {
              _subRules.insert(index + 1, clone);
              widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
            });
          },
          onDelete: () {
            setState(() {
              _subRules.removeAt(index);
              widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
            });
          },
        ),
      ),
    );
    if (updated != null && index < _subRules.length) {
      setState(() {
        _subRules[index] = updated;
        widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
      });
    }
  }

  Future<void> _openNestedSubRules(int index) async {
    final child = _subRules[index];
    final nextTrail = [
      ...widget.breadcrumb,
      child.incomingKeywords.trim().isEmpty ? 'Aturan ${index + 1}' : child.incomingKeywords.trim(),
    ];
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubRulesScreen(
          parentRule: child,
          breadcrumb: nextTrail,
          liveRootRule: widget.liveRootRule ?? widget.parentRule,
        ),
      ),
    );
    setState(() {
      widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
    });
    await _loadAllRulesTree();
  }

  Future<void> _confirmDelete(int index) async {
    final rule = _subRules[index];
    final ok = await GlassmorphismModal.showConfirmModal(
      context: context,
      title: 'Hapus Aturan Lanjutan?',
      message: 'Cabang "${rule.incomingKeywords}" beserta sub-cabangnya akan dihapus.',
      confirmText: 'Hapus',
      confirmColor: IosPalette.iosRed,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      setState(() {
        _subRules.removeAt(index);
        widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final panelBg = isDark ? const Color(0xFF040706) : Colors.white;
    final tabBg = isDark ? const Color(0xFF141A17) : const Color(0xFFF3F6F4);
    final borderColor = isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight;
    final subTitleColor = Colors.white.withOpacity(0.78);

    return Scaffold(
      backgroundColor: headerColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(true),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aturan lanjutan',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.parentRule.incomingKeywords.trim().isEmpty
                  ? 'Aturan Induk'
                  : widget.parentRule.incomingKeywords.trim(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: subTitleColor, fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AutoResponderPalette.accentGreen,
                  foregroundColor: const Color(0xFF062112),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                ),
                child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Breadcrumb: Aturan > !laporan > 1
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (int i = 0; i < widget.breadcrumb.length; i++) ...[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(Icons.chevron_right_rounded, size: 16, color: Colors.white.withOpacity(0.65)),
                      ),
                    Text(
                      widget.breadcrumb[i],
                      style: TextStyle(
                        color: i == widget.breadcrumb.length - 1 ? Colors.white : Colors.white.withOpacity(0.75),
                        fontSize: 13.5,
                        fontWeight: i == widget.breadcrumb.length - 1 ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Panel Utama
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              decoration: BoxDecoration(
                color: panelBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Segmented Tab: Aturan lanjutan | Loncat ke aturan (persis Screenshot 214107 & 214153)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: tabBg, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Expanded(
                          child: _segBtn('Aturan lanjutan', _activeTab == 0, isDark, () {
                            setState(() => _activeTab = 0);
                          }),
                        ),
                        Expanded(
                          child: _segBtn('Loncat ke aturan', _activeTab == 1, isDark, () {
                            setState(() => _activeTab = 1);
                          }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_activeTab == 0) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Aturan yang Anda tambahkan di sini hanya membalas setelah aturan ini membalas, seperti pilihan pada sebuah menu.',
                            style: TextStyle(
                              color: isDark ? Colors.white70 : const Color(0xFF475750),
                              fontSize: 12.8,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.info_outline_rounded, color: AutoResponderPalette.accentGreen, size: 20),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Expanded(
                      child: _subRules.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.account_tree_outlined,
                                    size: 42,
                                    color: isDark ? Colors.white24 : Colors.black26,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Belum ada aturan lanjutan (cabang)',
                                    style: TextStyle(
                                      color: isDark ? Colors.white54 : Colors.black54,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Tambahkan opsi seperti "1", "2", atau kata kunci lanjutan.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: isDark ? Colors.white38 : Colors.black45,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              itemCount: _subRules.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, idx) {
                                final sub = _subRules[idx];
                                return AutoResponderRuleCard(
                                  rule: sub,
                                  isDark: isDark,
                                  onTap: () => _editSubRule(idx),
                                  onOpenSubRules: () => _openNestedSubRules(idx),
                                  onToggle: (val) {
                                    setState(() {
                                      sub.isEnabled = val;
                                      widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
                                    });
                                  },
                                  onLongPress: () => _confirmDelete(idx),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _addSubRule,
                        icon: const Icon(Icons.add_rounded, color: AutoResponderPalette.accentGreen),
                        label: const Text(
                          'Tambah aturan',
                          style: TextStyle(
                            color: AutoResponderPalette.accentGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ] else ...[
                    // Tab Loncat ke aturan (persis Screenshot 214153 & 214117)
                    Row(
                      children: [
                        InkWell(
                          onTap: _openJumpPickerDialog,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: tabBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _selectedJumpLabel(),
                                  style: const TextStyle(
                                    color: AutoResponderPalette.accentGreen,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AutoResponderPalette.accentGreen,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_jumpToRulePath != null && _jumpToRulePath!.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            tooltip: 'Hapus loncatan',
                            icon: Icon(Icons.close_rounded, color: isDark ? Colors.white60 : Colors.black54),
                            onPressed: () {
                              setState(() {
                                _jumpToRulePath = null;
                                widget.parentRule.jumpToRulePath = null;
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            'Setelah balasan aturan ini, aturan lanjutan dari aturan yang dipilih yang membalas. Aturan yang dipilih itu sendiri tidak mengirim apa pun.',
                            style: TextStyle(
                              color: isDark ? Colors.white70 : const Color(0xFF475750),
                              fontSize: 12.8,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.info_outline_rounded, color: AutoResponderPalette.accentGreen, size: 20),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _segBtn(String label, bool selected, bool isDark, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 11),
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
            color: selected ? Colors.white : (isDark ? Colors.white60 : Colors.black54),
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }
}
