import 'package:flutter/material.dart';
import '../models/keyword_reply.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';
import 'add_edit_keyword_reply_screen.dart';

class SubRulesScreen extends StatefulWidget {
  final KeywordReply parentRule;
  final List<String> breadcrumb;

  const SubRulesScreen({
    super.key,
    required this.parentRule,
    required this.breadcrumb,
  });

  @override
  State<SubRulesScreen> createState() => _SubRulesScreenState();
}

class _SubRulesScreenState extends State<SubRulesScreen> {
  late List<KeywordReply> _subRules;

  @override
  void initState() {
    super.initState();
    _subRules = List<KeywordReply>.from(widget.parentRule.subRules);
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
        ),
      ),
    );
    setState(() {
      widget.parentRule.subRules = List<KeywordReply>.from(_subRules);
    });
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
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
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
                child: const Text(
                  'Selesai',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Breadcrumb: Aturan > !laporan > 1 (persis Screenshot 3)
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
                        color: i == widget.breadcrumb.length - 1
                            ? Colors.white
                            : Colors.white.withOpacity(0.75),
                        fontSize: 13.5,
                        fontWeight: i == widget.breadcrumb.length - 1 ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Container Utama Panel Gelap Membulat (persis Screenshot 3)
          Expanded(
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
              decoration: BoxDecoration(
                color: panelBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Info header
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

                  // Daftar Sub-Aturan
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

                  // Tombol "+ Tambah aturan" persis Screenshot 3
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
                        side: BorderSide(
                          color: isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight,
                        ),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
