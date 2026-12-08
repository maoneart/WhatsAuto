import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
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

  Future<void> _addExcludedContact() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Tambah Pengecualian Kontak',
      subtitle: 'Masukkan nama kontak sesuai di WhatsApp atau nomor HP (pisahkan dengan koma jika lebih dari satu).',
      initialValue: '',
      hintText: 'Contoh: Bos, +628123456789',
      maxLines: 2,
      confirmText: 'Tambah',
      icon: Icons.person_off_rounded,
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
          if (!widget.settings.excludedContacts.any(
            (e) => e.toLowerCase() == entry.toLowerCase(),
          )) {
            widget.settings.excludedContacts.add(entry);
          }
        }
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
    }
  }

  Future<void> _removeExcludedContact(int index) async {
    setState(() {
      widget.settings.excludedContacts.removeAt(index);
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
                subtitle: 'Hanya pengirim yang tersimpan di kontak',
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
    required VoidCallback onAdd,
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
                  Icon(itemIcon, size: 18, color: IosPalette.iosRed),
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
