import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import '../widgets/glassmorphism_modal.dart';

class ContactsTab extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onSettingsChanged;

  const ContactsTab({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends State<ContactsTab> {
  static const MethodChannel _serviceChannel = MethodChannel('com.maoneart.maoneauto/service');

  void _updateReplyTo(String value) async {
    setState(() {
      widget.settings.replyTo = value;
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  void _toggleGroups(bool val) async {
    setState(() {
      widget.settings.enableGroups = val;
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _addContactManual({
    required List<String> targetList,
    required String title,
    required String subtitle,
    required IconData icon,
  }) async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: title,
      subtitle: subtitle,
      initialValue: '',
      hintText: 'Contoh: Bos, +628123456789',
      maxLines: 2,
      confirmText: 'Tambah',
      icon: icon,
    );

    if (result != null && result.trim().isNotEmpty) {
      final entries = result
          .split(RegExp(r'[,;\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (entries.isEmpty) return;

      setState(() {
        for (final entry in entries) {
          if (!targetList.any((e) => e.toLowerCase() == entry.toLowerCase())) {
            targetList.add(entry);
          }
        }
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  Future<void> _pickFromPhoneContacts({
    required List<String> targetList,
    required String title,
  }) async {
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

    String formatEntry(Map<String, String> c) {
      final name = c['name'] ?? '';
      final phone = c['phone'] ?? '';
      if (name.isNotEmpty && phone.isNotEmpty) return '$name ($phone)';
      return name.isNotEmpty ? name : phone;
    }

    final selected = <String>{...targetList};
    String query = '';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = IosPalette.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = query.trim().toLowerCase();
            final filtered = q.isEmpty
                ? contacts
                : contacts.where((c) {
                    return c['name']!.toLowerCase().contains(q) ||
                        c['phone']!.toLowerCase().contains(q);
                  }).toList();

            return Container(
              height: MediaQuery.of(ctx).size.height * 0.78,
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.textSecondary.withOpacity(0.35),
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
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          '${selected.length} dipilih',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: IosPalette.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (v) => setModalState(() => query = v),
                      style: TextStyle(color: p.textPrimary, fontSize: 14.5),
                      decoration: InputDecoration(
                        hintText: 'Cari nama atau nomor HP...',
                        hintStyle: TextStyle(color: p.textSecondary),
                        prefixIcon: Icon(Icons.search_rounded, color: p.textSecondary, size: 20),
                        filled: true,
                        fillColor: p.bg,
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
                        final entry = formatEntry(c);
                        final isChecked = selected.any((e) => e.toLowerCase() == entry.toLowerCase());
                        return CheckboxListTile(
                          value: isChecked,
                          activeColor: IosPalette.accent,
                          title: Text(
                            c['name']!.isNotEmpty ? c['name']! : c['phone']!,
                            style: TextStyle(
                              color: p.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          subtitle: c['name']!.isNotEmpty && c['phone']!.isNotEmpty
                              ? Text(c['phone']!, style: TextStyle(color: p.textSecondary, fontSize: 12.5))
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
                                  foregroundColor: p.textPrimary,
                                  side: BorderSide(color: p.divider),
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
                                  backgroundColor: IosPalette.accent,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Simpan', style: TextStyle(fontWeight: FontWeight.w600)),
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
        targetList
          ..clear()
          ..addAll(selected);
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  Future<void> _addExcludedContact() => _addContactManual(
        targetList: widget.settings.excludedContacts,
        title: 'Tambah Pengecualian Kontak',
        subtitle: 'Masukkan nama kontak sesuai di WhatsApp atau nomor HP (pisahkan dengan koma jika lebih dari satu).',
        icon: Icons.person_off_rounded,
      );

  Future<void> _removeExcludedContact(int index) async {
    setState(() {
      widget.settings.excludedContacts.removeAt(index);
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _addSelectedContact() => _addContactManual(
        targetList: widget.settings.selectedContacts,
        title: 'Tambah Kontak Diizinkan',
        subtitle: 'Masukkan nama kontak sesuai di WhatsApp atau nomor HP yang boleh dibalas bot.',
        icon: Icons.person_add_alt_1_rounded,
      );

  Future<void> _removeSelectedContact(int index) async {
    setState(() {
      widget.settings.selectedContacts.removeAt(index);
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _addExcludedGroup() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Mute / Kecualikan Grup',
      subtitle: 'Masukkan nama grup WhatsApp yang tidak boleh dibalas otomatis oleh bot.',
      initialValue: '',
      hintText: 'Contoh: Grup Kerja, Keluarga Besar',
      maxLines: 2,
      confirmText: 'Tambah',
      icon: Icons.notifications_off_rounded,
    );

    if (result != null && result.trim().isNotEmpty) {
      final entries = result
          .split(RegExp(r'[,;\n]'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (entries.isEmpty) return;

      setState(() {
        for (final entry in entries) {
          if (!widget.settings.excludedGroups.any(
            (e) => e.toLowerCase() == entry.toLowerCase(),
          )) {
            widget.settings.excludedGroups.add(entry);
          }
        }
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  Future<void> _removeExcludedGroup(int index) async {
    setState(() {
      widget.settings.excludedGroups.removeAt(index);
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  void _editHeader() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Ubah Header Balasan',
      subtitle: 'Teks ini akan diletakkan di baris paling atas setiap balasan.',
      initialValue: widget.settings.replyHeaderText,
      hintText: 'Contoh: *[Balasan Otomatis]*',
      maxLines: 2,
      icon: Icons.short_text_rounded,
    );
    if (result != null) {
      setState(() {
        widget.settings.replyHeaderText = result;
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  void _editFooter() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Ubah Footer Balasan',
      subtitle: 'Teks ini akan diletakkan di baris paling bawah setiap balasan.',
      initialValue: widget.settings.replyFooterText,
      hintText: 'Contoh: _Terkirim via MaoneAuto_',
      maxLines: 2,
      icon: Icons.short_text_rounded,
    );
    if (result != null) {
      setState(() {
        widget.settings.replyFooterText = result;
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    final replyTo = widget.settings.replyTo;
    final enableGroups = widget.settings.enableGroups;
    final excludedContacts = widget.settings.excludedContacts;
    final selectedContacts = widget.settings.selectedContacts;
    final excludedGroups = widget.settings.excludedGroups;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        titleSpacing: 16,
        title: Text(
          'Kontak',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 24,
            color: p.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: [
          const IosSectionHeader('Balas Otomatis Ke', padding: EdgeInsets.fromLTRB(4, 8, 4, 8)),
          IosGroupedCard(
            children: [
              _buildTargetRow(
                p: p,
                title: 'Semua Orang',
                subtitle: 'Balas setiap pesan masuk tanpa filter',
                icon: Icons.public_rounded,
                iconColor: IosPalette.accent,
                value: 'all',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Daftar Kontak Saya',
                subtitle: selectedContacts.isEmpty
                    ? 'Semua kontak tersimpan (atau pilih kontak tertentu)'
                    : 'Hanya ${selectedContacts.length} kontak terpilih yang dibalas',
                icon: Icons.contacts_rounded,
                iconColor: IosPalette.iosBlue,
                value: 'contacts',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Kecuali Kontak Tertentu',
                subtitle: 'Balas semua kecuali nama/nomor di daftar blokir',
                icon: Icons.person_remove_rounded,
                iconColor: IosPalette.iosOrange,
                value: 'except_contacts',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Nomor Tak Dikenal Saja',
                subtitle: 'Hanya nomor baru yang belum tersimpan',
                icon: Icons.help_rounded,
                iconColor: IosPalette.iosPurple,
                value: 'except_phone',
                groupValue: replyTo,
              ),
            ],
          ),

          if (replyTo == 'contacts') ...[
            const IosSectionHeader(
              'Kontak Terpilih (Kosong = Semua Kontak Tersimpan)',
              padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
            ),
            _buildExclusionCard(
              p: p,
              items: selectedContacts,
              emptyText: 'Belum ada kontak dipilih. Semua kontak tersimpan akan dibalas.',
              addLabel: 'Ketik Nama / Nomor Manual',
              itemIcon: Icons.person_rounded,
              itemColor: IosPalette.accent,
              onAdd: _addSelectedContact,
              onPickContacts: () => _pickFromPhoneContacts(
                targetList: widget.settings.selectedContacts,
                title: 'Pilih Kontak yang Dibalas',
              ),
              onRemove: _removeSelectedContact,
            ),
          ],

          if (replyTo == 'except_contacts') ...[
            const IosSectionHeader(
              'Daftar Pengecualian Kontak / Nomor',
              padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
            ),
            _buildExclusionCard(
              p: p,
              items: excludedContacts,
              emptyText: 'Belum ada kontak atau nomor yang dikecualikan.',
              addLabel: 'Tambah Kontak / Nomor',
              itemIcon: Icons.person_off_rounded,
              onAdd: _addExcludedContact,
              onPickContacts: () => _pickFromPhoneContacts(
                targetList: widget.settings.excludedContacts,
                title: 'Pilih Kontak Dikecualikan',
              ),
              onRemove: _removeExcludedContact,
            ),
          ],

          const IosSectionHeader('Obrolan Grup', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            dividerIndent: 0,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    const IosIconBadge(
                      icon: Icons.groups_rounded,
                      color: IosPalette.accent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Balas di Grup WhatsApp',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            enableGroups
                                ? 'Bot aktif merespons pesan di grup'
                                : 'Pesan grup diabaikan',
                            style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: enableGroups,
                      activeTrackColor: IosPalette.accent,
                      onChanged: _toggleGroups,
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (enableGroups || excludedGroups.isNotEmpty) ...[
            const IosSectionHeader(
              'Grup yang Di-Mute (Dikecualikan)',
              padding: EdgeInsets.fromLTRB(4, 18, 4, 8),
            ),
            _buildExclusionCard(
              p: p,
              items: excludedGroups,
              emptyText: 'Belum ada grup yang di-mute. Semua grup akan dibalas.',
              addLabel: 'Tambah Nama Grup',
              itemIcon: Icons.notifications_off_rounded,
              onAdd: _addExcludedGroup,
              onRemove: _removeExcludedGroup,
            ),
          ],

          const IosSectionHeader('Format Header & Footer', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            dividerIndent: 56,
            children: [
              _buildFormatRow(
                p: p,
                icon: Icons.vertical_align_top_rounded,
                iconColor: IosPalette.iosBlue,
                title: 'Gunakan Header',
                valueText: widget.settings.replyHeaderText,
                enabled: widget.settings.enableReplyHeader,
                onEdit: _editHeader,
                onToggle: (val) async {
                  setState(() => widget.settings.enableReplyHeader = val);
                  await StorageService.saveSettings(widget.settings);
                  widget.onSettingsChanged();
                },
              ),
              _buildFormatRow(
                p: p,
                icon: Icons.vertical_align_bottom_rounded,
                iconColor: IosPalette.iosIndigo,
                title: 'Gunakan Footer',
                valueText: widget.settings.replyFooterText,
                enabled: widget.settings.enableReplyFooter,
                onEdit: _editFooter,
                onToggle: (val) async {
                  setState(() => widget.settings.enableReplyFooter = val);
                  await StorageService.saveSettings(widget.settings);
                  widget.onSettingsChanged();
                },
              ),
            ],
          ),

          if (widget.settings.enableReplyHeader || widget.settings.enableReplyFooter) ...[
            const IosSectionHeader('Pratinjau Pesan', padding: EdgeInsets.fromLTRB(4, 20, 4, 8)),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(14),
                border: p.isDark
                    ? null
                    : Border.all(color: Colors.black.withOpacity(0.04), width: 0.5),
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.bubbleBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.settings.enableReplyHeader &&
                        widget.settings.replyHeaderText.isNotEmpty) ...[
                      Text(
                        widget.settings.replyHeaderText,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: IosPalette.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                    Text(
                      'Halo Kak! Ada yang bisa kami bantu hari ini?',
                      style: TextStyle(fontSize: 13.5, color: p.textPrimary),
                    ),
                    if (widget.settings.enableReplyFooter &&
                        widget.settings.replyFooterText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        widget.settings.replyFooterText,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExclusionCard({
    required IosPalette p,
    required List<String> items,
    required String emptyText,
    required String addLabel,
    required IconData itemIcon,
    Color itemColor = IosPalette.iosRed,
    required VoidCallback onAdd,
    VoidCallback? onPickContacts,
    required Future<void> Function(int index) onRemove,
  }) {
    return IosGroupedCard(
      dividerIndent: 16,
      children: [
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Text(
              emptyText,
              style: TextStyle(fontSize: 13, color: p.textSecondary),
            ),
          )
        else
          ...List.generate(items.length, (i) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(itemIcon, size: 18, color: itemColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      items[i],
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: IosPalette.iosRed,
                      size: 20,
                    ),
                    onPressed: () => onRemove(i),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'Hapus',
                  ),
                ],
              ),
            );
          }),
        if (onPickContacts != null)
          InkWell(
            onTap: onPickContacts,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.contacts_rounded, color: IosPalette.iosBlue, size: 20),
                  SizedBox(width: 10),
                  Text(
                    'Pilih dari Kontak HP',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: IosPalette.iosBlue,
                    ),
                  ),
                ],
              ),
            ),
          ),
        InkWell(
          onTap: onAdd,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const Icon(Icons.add_circle_outline_rounded, color: IosPalette.accent, size: 20),
                const SizedBox(width: 10),
                Text(
                  addLabel,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: IosPalette.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTargetRow({
    required IosPalette p,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required String value,
    required String groupValue,
  }) {
    final isSelected = value == groupValue;
    return IosListRow(
      icon: icon,
      iconColor: iconColor,
      title: title,
      subtitle: subtitle,
      onTap: () => _updateReplyTo(value),
      trailing: Icon(
        isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
        color: isSelected ? IosPalette.accent : p.textSecondary.withOpacity(0.45),
        size: 22,
      ),
    );
  }

  Widget _buildFormatRow({
    required IosPalette p,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String valueText,
    required bool enabled,
    required VoidCallback onEdit,
    required ValueChanged<bool> onToggle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          IosIconBadge(icon: icon, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: onEdit,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valueText.isEmpty ? 'Ketuk untuk mengisi teks' : valueText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_rounded, size: 17, color: IosPalette.accent),
            onPressed: onEdit,
            tooltip: 'Ubah',
          ),
          CupertinoSwitch(
            value: enabled,
            activeTrackColor: IosPalette.accent,
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}
