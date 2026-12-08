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

  void _editHeader() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Ubah Header Balasan',
      subtitle: 'Teks ini akan diletakkan di baris paling atas setiap balasan.',
      initialValue: widget.settings.replyHeaderText,
      hintText: 'Contoh: *[Balasan Otomatis]*',
      maxLines: 2,
      icon: CupertinoIcons.text_alignleft,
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
      icon: CupertinoIcons.text_alignleft,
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
                subtitle: 'Balas setiap pesan masuk',
                icon: CupertinoIcons.globe,
                iconColor: IosPalette.accent,
                value: 'all',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Daftar Kontak Saya',
                subtitle: 'Hanya nomor yang tersimpan',
                icon: CupertinoIcons.person_crop_circle_fill,
                iconColor: IosPalette.iosBlue,
                value: 'contacts',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Kecuali Kontak Saya',
                subtitle: 'Abaikan kontak pribadi tersimpan',
                icon: CupertinoIcons.person_badge_minus_fill,
                iconColor: IosPalette.iosOrange,
                value: 'except_contacts',
                groupValue: replyTo,
              ),
              _buildTargetRow(
                p: p,
                title: 'Nomor Tak Dikenal Saja',
                subtitle: 'Hanya nomor baru belum tersimpan',
                icon: CupertinoIcons.question_circle_fill,
                iconColor: IosPalette.iosPurple,
                value: 'except_phone',
                groupValue: replyTo,
              ),
            ],
          ),

          const IosSectionHeader('Obrolan Grup', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            dividerIndent: 0,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    const IosIconBadge(
                      icon: CupertinoIcons.person_3_fill,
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

          const IosSectionHeader('Format Header & Footer', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            dividerIndent: 56,
            children: [
              _buildFormatRow(
                p: p,
                icon: CupertinoIcons.text_insert,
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
                icon: CupertinoIcons.text_append,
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
        isSelected ? CupertinoIcons.checkmark_alt_circle_fill : CupertinoIcons.circle,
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
            icon: const Icon(CupertinoIcons.pencil, size: 17, color: IosPalette.accent),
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
