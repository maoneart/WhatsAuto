import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../models/keyword_reply.dart';
import '../services/csv_service.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';
import 'add_edit_keyword_reply_screen.dart';
import 'settings_screen.dart';
import 'sub_rules_screen.dart';
import 'test_reply_simulator_screen.dart';

class HomeTab extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onSettingsChanged;
  final bool isNotificationPermissionGranted;
  final bool isListenerConnected;
  final VoidCallback? onRequestPermission;
  final VoidCallback? onOpenAppDetails;
  final VoidCallback? onRebindService;

  const HomeTab({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    this.isNotificationPermissionGranted = true,
    this.isListenerConnected = true,
    this.onRequestPermission,
    this.onOpenAppDetails,
    this.onRebindService,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  List<KeywordReply> _rules = [];
  bool _isLoading = true;
  bool _showSearch = false;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadRules();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRules() async {
    final loaded = await StorageService.loadKeywordReplies();
    if (!mounted) return;
    setState(() {
      _rules = loaded;
      _isLoading = false;
    });
  }

  Future<void> _persistRules() async {
    await StorageService.saveKeywordReplies(_rules);
    if (!widget.settings.isKeywordReplyEnabled && _rules.isNotEmpty) {
      widget.settings.isKeywordReplyEnabled = true;
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  Future<void> _toggleAutoReply(bool val) async {
    if (val && !widget.isNotificationPermissionGranted) {
      widget.onRequestPermission?.call();
      return;
    }
    setState(() {
      widget.settings.isAutoReplyEnabled = val;
      if (val) widget.settings.isKeywordReplyEnabled = true;
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _addRule() async {
    final created = await Navigator.of(context).push<KeywordReply>(
      MaterialPageRoute(
        builder: (_) => AddEditKeywordReplyScreen(ruleNumber: _rules.length + 1),
      ),
    );
    if (created != null) {
      setState(() => _rules.add(created));
      await _persistRules();
    }
  }

  Future<void> _editRule(int index) async {
    final updated = await Navigator.of(context).push<KeywordReply>(
      MaterialPageRoute(
        builder: (_) => AddEditKeywordReplyScreen(
          existingRule: _rules[index],
          ruleNumber: index + 1,
          onDuplicate: (clone) async {
            setState(() => _rules.insert(index + 1, clone));
            await _persistRules();
          },
          onDelete: () async {
            setState(() => _rules.removeAt(index));
            await _persistRules();
          },
        ),
      ),
    );
    if (updated != null && index < _rules.length) {
      setState(() => _rules[index] = updated);
      await _persistRules();
    }
  }

  Future<void> _openSubRules(int index) async {
    final rule = _rules[index];
    final label = rule.incomingKeywords.trim().isEmpty
        ? 'Aturan ${index + 1}'
        : rule.incomingKeywords.trim();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubRulesScreen(
          parentRule: rule,
          breadcrumb: ['Aturan', label],
        ),
      ),
    );
    setState(() {});
    await _persistRules();
  }

  void _quickTestRule(KeywordReply rule) {
    final raw = rule.incomingKeywords.trim();
    final sample = (rule.matchType == 'all' || raw == '*' || raw.isEmpty)
        ? 'halo'
        : raw.split(RegExp(r'[,;\n]')).first.replaceAll('*', '').trim();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TestReplySimulatorScreen(initialMessage: sample.isEmpty ? 'halo' : sample),
      ),
    );
  }

  Future<void> _confirmDeleteRule(int index) async {
    final rule = _rules[index];
    final ok = await GlassmorphismModal.showConfirmModal(
      context: context,
      title: 'Hapus Aturan?',
      message: 'Aturan "${rule.incomingKeywords}" beserta semua cabangnya akan dihapus permanen.',
      confirmText: 'Hapus',
      confirmColor: IosPalette.iosRed,
      icon: Icons.delete_outline_rounded,
    );
    if (ok == true) {
      setState(() => _rules.removeAt(index));
      await _persistRules();
    }
  }

  Future<void> _importCsv() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );
      if (result == null || result.files.single.path == null) return;
      final content = await File(result.files.single.path!).readAsString();
      final parsed = CsvService.parseKeywordRepliesCsv(content);
      if (parsed.isEmpty) {
        if (!mounted) return;
        await GlassmorphismModal.showAlertModal(
          context: context,
          title: 'CSV Kosong',
          message: 'Tidak ada baris aturan valid yang ditemukan di file CSV.',
          icon: Icons.warning_amber_rounded,
          iconColor: IosPalette.iosOrange,
        );
        return;
      }
      setState(() => _rules.addAll(parsed));
      await _persistRules();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berhasil mengimpor ${parsed.length} aturan dari CSV')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal impor CSV: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _exportCsv() async {
    if (_rules.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada aturan untuk diekspor')),
      );
      return;
    }
    try {
      final path = await CsvService.saveKeywordCsvToDownload(_rules);
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'CSV Tersimpan',
        message: 'Daftar aturan berhasil diekspor ke:\n$path',
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal ekspor CSV: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _exportJsonRules() async {
    if (_rules.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada aturan untuk diekspor')),
      );
      return;
    }
    try {
      final ts = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'MaoneAuto_Rules_$ts.json';
      final jsonStr = const JsonEncoder.withIndent('  ').convert(
        _rules.map((r) => r.toJson()).toList(),
      );
      final dlDir = Directory('/sdcard/Download');
      if (!await dlDir.exists()) await dlDir.create(recursive: true);
      final file = File('${dlDir.path}/$fileName');
      await file.writeAsString(jsonStr);
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'JSON Pohon Aturan Tersimpan',
        message: 'Seluruh aturan + cabang + pengaturan berhasil diekspor ke:\n${file.path}',
        icon: Icons.check_circle_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal ekspor JSON: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _importJsonRules() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.single.path == null) return;
      final content = await File(result.files.single.path!).readAsString();
      final decoded = json.decode(content);
      if (decoded is! List) {
        throw Exception('Format JSON harus berupa daftar aturan [...]');
      }
      final parsed = decoded
          .whereType<Map>()
          .map((m) => KeywordReply.fromJson(Map<String, dynamic>.from(m)))
          .toList();
      if (parsed.isEmpty) {
        if (!mounted) return;
        await GlassmorphismModal.showAlertModal(
          context: context,
          title: 'JSON Kosong',
          message: 'Tidak ada aturan valid di dalam file JSON.',
          icon: Icons.warning_amber_rounded,
          iconColor: IosPalette.iosOrange,
        );
        return;
      }
      setState(() => _rules.addAll(parsed));
      await _persistRules();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berhasil mengimpor ${parsed.length} aturan (beserta cabang) dari JSON')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal impor JSON: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _openSettings() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          settings: widget.settings,
          onSettingsChanged: widget.onSettingsChanged,
          isNotificationPermissionGranted: widget.isNotificationPermissionGranted,
          onRequestPermission: () => widget.onRequestPermission?.call(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final bgColor = isDark ? AutoResponderPalette.bgDark : AutoResponderPalette.bgLight;
    final isEnabled = widget.settings.isAutoReplyEnabled;
    final hasIssue = !widget.isNotificationPermissionGranted || !widget.isListenerConnected;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: headerColor,
        elevation: 0,
        titleSpacing: 16,
        title: const Text(
          'MaoneAuto',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 21,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          // Master Switch langsung di Header persis Screenshot 1 AutoResponder
          Center(
            child: Transform.scale(
              scale: 0.85,
              child: CupertinoSwitch(
                value: isEnabled,
                activeTrackColor: AutoResponderPalette.accentGreen,
                inactiveTrackColor: Colors.black26,
                onChanged: _toggleAutoReply,
              ),
            ),
          ),
          // Tombol Cari Aturan di Header
          IconButton(
            icon: Icon(_showSearch ? Icons.close_rounded : Icons.search_rounded, color: Colors.white, size: 22),
            tooltip: 'Cari Aturan',
            onPressed: () {
              setState(() {
                _showSearch = !_showSearch;
                if (!_showSearch) {
                  _searchQuery = '';
                  _searchCtrl.clear();
                }
              });
            },
          ),
          // 1-satunya Tombol Simulator / Tanggapan Uji di Header
          IconButton(
            icon: const Icon(Icons.mark_chat_unread_outlined, color: Colors.white, size: 22),
            tooltip: 'Tanggapan Uji / Simulator',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TestReplySimulatorScreen()),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
            onSelected: (v) {
              if (v == 'settings') _openSettings();
              if (v == 'import_csv') _importCsv();
              if (v == 'export_csv') _exportCsv();
              if (v == 'import_json') _importJsonRules();
              if (v == 'export_json') _exportJsonRules();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'import_csv', child: Text('Impor Aturan CSV')),
              PopupMenuItem(value: 'export_csv', child: Text('Ekspor Aturan CSV')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'import_json', child: Text('Impor Pohon Aturan (JSON)')),
              PopupMenuItem(value: 'export_json', child: Text('Ekspor Pohon Aturan (JSON)')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'settings', child: Text('Pengaturan')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRule,
        backgroundColor: isDark ? const Color(0xFF0E6E47) : AutoResponderPalette.headerLight,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AutoResponderPalette.accentGreen))
          : Column(
              children: [
                if (_showSearch)
                  Container(
                    color: headerColor,
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      style: const TextStyle(color: Colors.white, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'Cari pemicu atau isi balasan...',
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.65), fontSize: 13.5),
                        prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70, size: 20),
                        filled: true,
                        fillColor: Colors.black.withOpacity(0.22),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                if (hasIssue)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: _buildPermissionBanner(isDark),
                  ),
                Expanded(
                  child: _rules.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
                          children: [_buildEmptyState(isDark)],
                        )
                      : (_searchQuery.trim().isNotEmpty
                          ? _buildFilteredRulesList(isDark)
                          : ReorderableListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
                              buildDefaultDragHandles: false,
                              itemCount: _rules.length,
                              onReorder: (oldIndex, newIndex) async {
                                setState(() {
                                  if (newIndex > oldIndex) newIndex -= 1;
                                  final item = _rules.removeAt(oldIndex);
                                  _rules.insert(newIndex, item);
                                });
                                await _persistRules();
                              },
                              itemBuilder: (_, i) {
                                final r = _rules[i];
                                return Padding(
                                  key: ValueKey('rule_${r.id}_$i'),
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: AutoResponderRuleCard(
                                    rule: r,
                                    isDark: isDark,
                                    onTap: () => _editRule(i),
                                    onOpenSubRules: () => _openSubRules(i),
                                    onToggle: (val) async {
                                      setState(() => _rules[i].isEnabled = val);
                                      await _persistRules();
                                    },
                                    onLongPress: () => _confirmDeleteRule(i),
                                    onQuickTest: () => _quickTestRule(r),
                                    dragHandle: ReorderableDragStartListener(
                                      index: i,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                                        child: Icon(
                                          Icons.unfold_more_rounded,
                                          size: 20,
                                          color: isDark ? const Color(0xFF7D9187) : const Color(0xFF6B7F75),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )),
                ),
              ],
            ),
    );
  }

  Widget _buildFilteredRulesList(bool isDark) {
    final q = _searchQuery.trim().toLowerCase();
    final matches = <int>[];
    for (int i = 0; i < _rules.length; i++) {
      final r = _rules[i];
      if (r.incomingKeywords.toLowerCase().contains(q) ||
          r.replyMessage.toLowerCase().contains(q) ||
          r.extraReplies.any((e) => e.toLowerCase().contains(q))) {
        matches.add(i);
      }
    }
    if (matches.isEmpty) {
      return Center(
        child: Text(
          'Tidak ada aturan yang cocok dengan "$_searchQuery".',
          style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13.5),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 92),
      itemCount: matches.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, idx) {
        final realIdx = matches[idx];
        return AutoResponderRuleCard(
          rule: _rules[realIdx],
          isDark: isDark,
          onTap: () => _editRule(realIdx),
          onOpenSubRules: () => _openSubRules(realIdx),
          onToggle: (val) async {
            setState(() => _rules[realIdx].isEnabled = val);
            await _persistRules();
          },
          onLongPress: () => _confirmDeleteRule(realIdx),
          onQuickTest: () => _quickTestRule(_rules[realIdx]),
        );
      },
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Container(
      margin: const EdgeInsets.only(top: 40),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: isDark ? AutoResponderPalette.cardDark : AutoResponderPalette.cardLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AutoResponderPalette.borderDark : AutoResponderPalette.borderLight,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bolt_rounded, color: AutoResponderPalette.accentGreen, size: 30),
          ),
          const SizedBox(height: 14),
          Text(
            'Belum Ada Aturan Balasan',
            style: TextStyle(
              color: isDark ? Colors.white : const Color(0xFF111815),
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Buat aturan 1 perintah, multi-balasan berurutan, atau aturan lanjutan bercabang langsung dari tombol + di kanan bawah.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isDark ? Colors.white60 : Colors.black54,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _addRule,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Buat Aturan Pertama', style: TextStyle(fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AutoResponderPalette.accentGreen,
              foregroundColor: const Color(0xFF062112),
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionBanner(bool isDark) {
    final isPermMissing = !widget.isNotificationPermissionGranted;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: IosPalette.iosOrange.withOpacity(isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: IosPalette.iosOrange.withOpacity(0.4), width: 0.9),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: IosPalette.iosOrange, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPermMissing ? 'Izin Notifikasi Diperlukan' : 'Layanan Listener Terputus',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : const Color(0xFF111815),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isPermMissing
                      ? 'Aktifkan akses notifikasi agar bot bisa membalas.'
                      : 'Ketuk Pulihkan untuk menyambungkan ulang.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: isPermMissing ? widget.onRequestPermission : widget.onRebindService,
            style: TextButton.styleFrom(
              backgroundColor: IosPalette.iosOrange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(
              isPermMissing ? 'Aktifkan' : 'Pulihkan',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
