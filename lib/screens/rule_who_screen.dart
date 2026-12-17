import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/ios_theme.dart';
import '../widgets/autoresponder_rule_card.dart';
import '../widgets/glassmorphism_modal.dart';

class RuleWhoResult {
  final String targetScope;
  final List<String> specificContacts;
  final List<String> ignoredContacts;

  RuleWhoResult({
    required this.targetScope,
    required this.specificContacts,
    required this.ignoredContacts,
  });
}

class RuleWhoScreen extends StatefulWidget {
  final String ruleTitle;
  final String initialScope;
  final List<String> initialSpecific;
  final List<String> initialIgnored;

  const RuleWhoScreen({
    super.key,
    required this.ruleTitle,
    required this.initialScope,
    required this.initialSpecific,
    required this.initialIgnored,
  });

  @override
  State<RuleWhoScreen> createState() => _RuleWhoScreenState();
}

class _RuleWhoScreenState extends State<RuleWhoScreen> {
  static const MethodChannel _serviceChannel = MethodChannel('com.maoneart.maoneauto/service');

  late String _scope;
  late List<String> _specific;
  late List<String> _ignored;
  final TextEditingController _specificCtrl = TextEditingController();
  final TextEditingController _ignoredCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
    _specific = List<String>.from(widget.initialSpecific);
    _ignored = List<String>.from(widget.initialIgnored);
  }

  @override
  void dispose() {
    _specificCtrl.dispose();
    _ignoredCtrl.dispose();
    super.dispose();
  }

  void _addTypedEntries(TextEditingController ctrl, List<String> target) {
    final raw = ctrl.text.trim();
    if (raw.isEmpty) return;
    final parts = raw.split(RegExp(r'[,;\n]')).map((e) => e.trim()).where((e) => e.isNotEmpty);
    setState(() {
      for (final p in parts) {
        if (!target.any((e) => e.toLowerCase() == p.toLowerCase())) {
          target.add(p);
        }
      }
      ctrl.clear();
    });
  }

  Future<void> _pickFromContacts(List<String> target, String title) async {
    List<Map<String, String>> contacts = [];
    try {
      final raw = await _serviceChannel.invokeMethod<List<dynamic>>('getDeviceContacts');
      if (raw != null) {
        contacts = raw
            .whereType<Map>()
            .map((m) => {
                  'name': (m['name'] ?? '').toString().trim(),
                  'phone': (m['phone'] ?? '').toString().trim(),
                })
            .where((m) => m['name']!.isNotEmpty || m['phone']!.isNotEmpty)
            .toList();
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Akses Kontak Diperlukan',
        message: e.message ?? 'Izinkan akses kontak agar dapat memilih dari buku telepon HP.',
        icon: Icons.contacts_rounded,
        iconColor: IosPalette.iosOrange,
      );
      return;
    }

    if (!mounted) return;
    if (contacts.isEmpty) {
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Kontak Kosong',
        message: 'Tidak ada kontak yang ditemukan di perangkat.',
        icon: Icons.contacts_rounded,
      );
      return;
    }

    String fmt(Map<String, String> c) {
      final n = c['name'] ?? '';
      final p = c['phone'] ?? '';
      if (n.isNotEmpty && p.isNotEmpty) return '$n ($p)';
      return n.isNotEmpty ? n : p;
    }

    final selected = <String>{...target};
    String query = '';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? contacts
                : contacts.where((c) => c['name']!.toLowerCase().contains(q) || c['phone']!.toLowerCase().contains(q)).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.78,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141B17) : Colors.white,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : const Color(0xFF111815),
                            ),
                          ),
                        ),
                        Text(
                          '${selected.length} dipilih',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AutoResponderPalette.accentGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (v) => setModalState(() => query = v),
                      style: TextStyle(color: isDark ? Colors.white : const Color(0xFF111815), fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau nomor HP...',
                        hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
                        prefixIcon: Icon(Icons.search_rounded, color: isDark ? Colors.white54 : Colors.black45),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF0A0F0D) : const Color(0xFFF2F5F3),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final c = filtered[idx];
                        final entry = fmt(c);
                        final checked = selected.any((e) => e.toLowerCase() == entry.toLowerCase());
                        return CheckboxListTile(
                          value: checked,
                          activeColor: AutoResponderPalette.accentGreen,
                          checkColor: const Color(0xFF062112),
                          title: Text(
                            c['name']!.isNotEmpty ? c['name']! : c['phone']!,
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF111815),
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: c['name']!.isNotEmpty && c['phone']!.isNotEmpty
                              ? Text(c['phone']!, style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 12.5))
                              : null,
                          onChanged: (val) {
                            setModalState(() {
                              if (val == true) {
                                selected.add(entry);
                              } else {
                                selected.removeWhere((e) => e.toLowerCase() == entry.toLowerCase());
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      child: Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: isDark ? Colors.white : const Color(0xFF111815),
                                  side: BorderSide(color: isDark ? Colors.white24 : Colors.black26),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Batal', style: TextStyle(fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AutoResponderPalette.accentGreen,
                                  foregroundColor: const Color(0xFF062112),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w700)),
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
          },
        );
      },
    );

    if (confirmed == true) {
      setState(() {
        target
          ..clear()
          ..addAll(selected);
      });
    }
  }

  void _done() {
    _addTypedEntries(_specificCtrl, _specific);
    _addTypedEntries(_ignoredCtrl, _ignored);
    Navigator.of(context).pop(
      RuleWhoResult(
        targetScope: _scope,
        specificContacts: _specific,
        ignoredContacts: _ignored,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerColor = isDark ? AutoResponderPalette.headerDark : AutoResponderPalette.headerLight;
    final cardBg = isDark ? const Color(0xFF040706) : Colors.white;
    final inputBg = isDark ? const Color(0xFF141A17) : const Color(0xFFF3F6F4);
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
          onPressed: _done,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Siapa',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.ruleTitle,
              style: TextStyle(color: Colors.white.withOpacity(0.75), fontSize: 12.5),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: ElevatedButton(
                onPressed: _done,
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 28),
        children: [
          // 1. Penerima: Individu | Grup | Keduanya (persis Screenshot 7)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(22)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Penerima',
                  style: TextStyle(color: textPrimary, fontSize: 16.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: inputBg, borderRadius: BorderRadius.circular(14)),
                  child: Row(
                    children: [
                      _scopeTab('Individu', 'individual', isDark),
                      _scopeTab('Grup', 'group', isDark),
                      _scopeTab('Keduanya', 'all', isDark),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // 2. Kontak tertentu (persis Screenshot 7)
          _buildContactListCard(
            title: 'Kontak tertentu',
            helper: 'Kosong berarti semua orang mendapat balasan.',
            controller: _specificCtrl,
            list: _specific,
            cardBg: cardBg,
            inputBg: inputBg,
            borderColor: borderColor,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
            isDark: isDark,
            onPickContacts: () => _pickFromContacts(_specific, 'Pilih Kontak Tertentu'),
          ),
          const SizedBox(height: 14),

          // 3. Kontak yang diabaikan (persis Screenshot 7)
          _buildContactListCard(
            title: 'Kontak yang diabaikan',
            helper: 'Mereka tidak pernah mendapat balasan aturan ini, meskipun juga tercantum di atas.',
            controller: _ignoredCtrl,
            list: _ignored,
            cardBg: cardBg,
            inputBg: inputBg,
            borderColor: borderColor,
            textPrimary: textPrimary,
            textSecondary: textSecondary,
            isDark: isDark,
            onPickContacts: () => _pickFromContacts(_ignored, 'Pilih Kontak Diabaikan'),
          ),
        ],
      ),
    );
  }

  Widget _scopeTab(String label, String val, bool isDark) {
    final selected = _scope == val;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _scope = val),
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
      ),
    );
  }

  Widget _buildContactListCard({
    required String title,
    required String helper,
    required TextEditingController controller,
    required List<String> list,
    required Color cardBg,
    required Color inputBg,
    required Color borderColor,
    required Color textPrimary,
    required Color textSecondary,
    required bool isDark,
    required VoidCallback onPickContacts,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(color: textPrimary, fontSize: 16.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    onSubmitted: (_) => _addTypedEntries(controller, list),
                    style: TextStyle(color: textPrimary, fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText: 'Ketik nama, grup, atau nomor',
                      hintStyle: TextStyle(color: textSecondary),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline_rounded, color: AutoResponderPalette.accentGreen),
                  onPressed: () => _addTypedEntries(controller, list),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            helper,
            style: TextStyle(color: textSecondary, fontSize: 12.2, height: 1.35),
          ),
          if (list.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: list.map((item) {
                return Chip(
                  label: Text(
                    item,
                    style: TextStyle(color: textPrimary, fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: isDark ? AutoResponderPalette.pillBgDark : AutoResponderPalette.pillBgLight,
                  deleteIcon: const Icon(Icons.close_rounded, size: 16, color: AutoResponderPalette.accentGreen),
                  onDeleted: () => setState(() => list.remove(item)),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton(
              onPressed: onPickContacts,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor, width: 1.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Tambahkan dari kontak',
                style: TextStyle(
                  color: AutoResponderPalette.accentGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
