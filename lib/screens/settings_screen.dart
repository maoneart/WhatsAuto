import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../main.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import '../widgets/glassmorphism_modal.dart';
import 'about_screen.dart';

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onSettingsChanged;
  final bool isNotificationPermissionGranted;
  final VoidCallback onRequestPermission;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    required this.isNotificationPermissionGranted,
    required this.onRequestPermission,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const MethodChannel _serviceChannel = MethodChannel('com.maoneart.maoneauto/service');

  Future<void> _setDarkMode(bool isDark) async {
    setState(() {
      widget.settings.isDarkMode = isDark;
    });
    appDarkModeNotifier.value = isDark;
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  TimeOfDay _parseTime(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 17;
    final m = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickScheduleTime({required bool isStart}) async {
    final initial = _parseTime(isStart ? widget.settings.activeStartTime : widget.settings.activeEndTime);
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      if (isStart) {
        widget.settings.activeStartTime = _formatTime(picked);
      } else {
        widget.settings.activeEndTime = _formatTime(picked);
      }
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _editAutoPauseMinutes() async {
    final res = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Durasi Auto-Pause Manual',
      subtitle: 'Menit jeda otomatis setelah Anda membalas manual di WhatsApp.',
      initialValue: widget.settings.autoPauseMinutes.toString(),
      hintText: 'Contoh: 15',
      confirmText: 'Simpan',
      icon: Icons.pan_tool_rounded,
    );
    if (res == null) return;
    final mins = int.tryParse(res.trim());
    if (mins == null || mins < 1 || mins > 1440) {
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Angka Tidak Valid',
        message: 'Masukkan durasi antara 1 hingga 1440 menit.',
        icon: Icons.warning_amber_rounded,
        iconColor: IosPalette.iosOrange,
      );
      return;
    }
    setState(() {
      widget.settings.autoPauseMinutes = mins;
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  Future<void> _openCooldownHistorySheet() async {
    List<Map<String, dynamic>> items = [];
    try {
      final raw = await _serviceChannel.invokeMethod<List<dynamic>>('getCooldownContacts');
      if (raw != null) {
        items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      }
    } catch (_) {}

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = IosPalette.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.72,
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
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Riwayat Kontak (${items.length})',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                        if (items.isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              final ok = await GlassmorphismModal.showConfirmModal(
                                context: ctx,
                                title: 'Reset Semua Cooldown?',
                                message: 'Semua catatan riwayat kontak di database APK akan dihapus sehingga pesan sambutan dapat terkirim ulang.',
                                confirmText: 'Reset Semua',
                                confirmColor: IosPalette.iosRed,
                                icon: Icons.delete_sweep_rounded,
                              );
                              if (ok == true) {
                                await _serviceChannel.invokeMethod('resetContactCooldown', {'key': ''});
                                setModalState(() => items.clear());
                              }
                            },
                            child: const Text(
                              'Reset Semua',
                              style: TextStyle(color: IosPalette.iosRed, fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              'Belum ada kontak yang tercatat dalam database riwayat chat.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            itemCount: items.length,
                            separatorBuilder: (_, __) => Divider(height: 1, color: p.divider.withOpacity(0.5)),
                            itemBuilder: (_, i) {
                              final item = items[i];
                              final key = (item['key'] ?? '').toString();
                              final displayName = (item['displayName'] ?? '').toString().trim();
                              final chatCount = (item['chatCount'] as num?)?.toInt() ?? 1;
                              final lastMs = (item['lastChatMs'] as num?)?.toInt() ?? 0;
                              final dt = DateTime.fromMillisecondsSinceEpoch(lastMs);
                              final cooldownDays = widget.settings.welcomeCooldownDays > 0
                                  ? widget.settings.welcomeCooldownDays
                                  : 30;
                              final daysAgo = DateTime.now().difference(dt).inDays;
                              final remaining = cooldownDays - daysAgo;
                              final statusText = daysAgo >= cooldownDays
                                  ? 'Lewat $cooldownDays hari (siap disapa lagi)'
                                  : 'Aktif jeda ($remaining hari tersisa)';
                              final dateStr =
                                  '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                              final titleText = displayName.isNotEmpty
                                  ? displayName
                                  : (key.startsWith('phone_') ? '+${key.substring(6)}' : key);

                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  titleText,
                                  style: TextStyle(
                                    color: p.textPrimary,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14.5,
                                  ),
                                ),
                                subtitle: Text(
                                  '$chatCount× chat • $dateStr • $statusText',
                                  style: TextStyle(color: p.textSecondary, fontSize: 12),
                                ),
                                trailing: TextButton(
                                  onPressed: () async {
                                    await _serviceChannel.invokeMethod('resetContactCooldown', {'key': key});
                                    setModalState(() => items.removeAt(i));
                                  },
                                  child: const Text('Reset', style: TextStyle(color: IosPalette.accent)),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _exportBackup() async {
    try {
      final jsonStr = await StorageService.exportFullBackupJson();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'MaoneAuto_Backup_$ts.json';
      File? savedFile;

      try {
        final dlDir = Directory('/sdcard/Download');
        if (await dlDir.exists()) {
          final f = File('${dlDir.path}/$fileName');
          await f.writeAsString(jsonStr);
          savedFile = f;
        }
      } catch (_) {}

      if (savedFile == null) {
        final appDir = await getApplicationDocumentsDirectory();
        final f = File('${appDir.path}/$fileName');
        await f.writeAsString(jsonStr);
        savedFile = f;
        await Share.shareXFiles([XFile(f.path)], text: 'Backup Pengaturan MaoneAuto');
      }

      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Backup Berhasil',
        message: 'Pengaturan disimpan ke:\n${savedFile.path}',
        icon: Icons.cloud_done_rounded,
        iconColor: IosPalette.accent,
      );
    } catch (e) {
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Gagal Backup',
        message: e.toString(),
        icon: Icons.error_outline_rounded,
        iconColor: IosPalette.iosRed,
      );
    }
  }

  Future<void> _importBackup() async {
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (picked == null || picked.files.single.path == null) return;
      final raw = await File(picked.files.single.path!).readAsString();
      await StorageService.importFullBackupJson(raw);
      final reloaded = await StorageService.loadSettings();

      setState(() {
        widget.settings
          ..isAutoReplyEnabled = reloaded.isAutoReplyEnabled
          ..defaultReply = reloaded.defaultReply
          ..replyTo = reloaded.replyTo
          ..enableGroups = reloaded.enableGroups
          ..welcomeMessageEnabled = reloaded.welcomeMessageEnabled
          ..welcomeMessage = reloaded.welcomeMessage
          ..welcomeCooldownDays = reloaded.welcomeCooldownDays
          ..aiReplyEnabled = reloaded.aiReplyEnabled
          ..aiReplyPersonal = reloaded.aiReplyPersonal
          ..aiReplyGroup = reloaded.aiReplyGroup
          ..aiProvider = reloaded.aiProvider
          ..aiApiKey = reloaded.aiApiKey
          ..aiCustomPrompt = reloaded.aiCustomPrompt
          ..serverWebhookUrl = reloaded.serverWebhookUrl
          ..supportedApps = reloaded.supportedApps
          ..isKeywordReplyEnabled = reloaded.isKeywordReplyEnabled
          ..onlyReplyKeywords = reloaded.onlyReplyKeywords
          ..enableReplyHeader = reloaded.enableReplyHeader
          ..replyHeaderText = reloaded.replyHeaderText
          ..enableReplyFooter = reloaded.enableReplyFooter
          ..replyFooterText = reloaded.replyFooterText
          ..replyDelaySeconds = reloaded.replyDelaySeconds
          ..replyTimeMode = reloaded.replyTimeMode
          ..isDarkMode = reloaded.isDarkMode
          ..excludedContacts = reloaded.excludedContacts
          ..selectedContacts = reloaded.selectedContacts
          ..excludedGroups = reloaded.excludedGroups
          ..activeHoursEnabled = reloaded.activeHoursEnabled
          ..activeStartTime = reloaded.activeStartTime
          ..activeEndTime = reloaded.activeEndTime
          ..activeDays = reloaded.activeDays
          ..autoPauseOnManualReply = reloaded.autoPauseOnManualReply
          ..autoPauseMinutes = reloaded.autoPauseMinutes;
      });
      appDarkModeNotifier.value = reloaded.isDarkMode;
      widget.onSettingsChanged();

      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Restore Berhasil',
        message: 'Seluruh pengaturan, kontak, kata kunci, dan menu berhasil dipulihkan.',
        icon: Icons.check_circle_rounded,
        iconColor: IosPalette.accent,
      );
    } catch (e) {
      if (!mounted) return;
      await GlassmorphismModal.showAlertModal(
        context: context,
        title: 'Gagal Restore',
        message: 'Pastikan file JSON backup valid: $e',
        icon: Icons.error_outline_rounded,
        iconColor: IosPalette.iosRed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    final isDark = widget.settings.isDarkMode;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: p.textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Pengaturan',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: p.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const IosSectionHeader('Tampilan', padding: EdgeInsets.fromLTRB(4, 8, 4, 8)),
          IosGroupedCard(
            dividerIndent: 0,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _ThemeOptionCard(
                            label: 'Terang (White)',
                            icon: Icons.wb_sunny_rounded,
                            isSelected: !isDark,
                            previewBg: const Color(0xFFF2F2F7),
                            previewCard: Colors.white,
                            previewText: const Color(0xFF1C1C1E),
                            onTap: () => _setDarkMode(false),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _ThemeOptionCard(
                            label: 'Gelap (Dark)',
                            icon: Icons.dark_mode_rounded,
                            isSelected: isDark,
                            previewBg: const Color(0xFF000000),
                            previewCard: const Color(0xFF1C1C1E),
                            previewText: Colors.white,
                            onTap: () => _setDarkMode(true),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const IosSectionHeader('Jadwal & Otomatisasi Cerdas', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const IosIconBadge(icon: Icons.schedule_rounded, color: IosPalette.iosPurple),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jadwal Aktif Bot',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.settings.activeHoursEnabled
                                ? 'Aktif ${widget.settings.activeStartTime} - ${widget.settings.activeEndTime}'
                                : 'Nonaktif (bot aktif 24 jam)',
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: widget.settings.activeHoursEnabled,
                      activeTrackColor: IosPalette.accent,
                      onChanged: (val) async {
                        setState(() => widget.settings.activeHoursEnabled = val);
                        await StorageService.saveSettings(widget.settings);
                        widget.onSettingsChanged();
                      },
                    ),
                  ],
                ),
              ),
              if (widget.settings.activeHoursEnabled) ...[
                IosListRow(
                  icon: Icons.play_circle_outline_rounded,
                  iconColor: IosPalette.accent,
                  title: 'Jam Mulai Aktif',
                  trailing: Text(
                    widget.settings.activeStartTime,
                    style: const TextStyle(color: IosPalette.accent, fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  onTap: () => _pickScheduleTime(isStart: true),
                ),
                IosListRow(
                  icon: Icons.stop_circle_outlined,
                  iconColor: IosPalette.iosOrange,
                  title: 'Jam Selesai Aktif',
                  trailing: Text(
                    widget.settings.activeEndTime,
                    style: const TextStyle(color: IosPalette.iosOrange, fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  onTap: () => _pickScheduleTime(isStart: false),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(7, (idx) {
                      const labels = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
                      final dayNum = idx + 1;
                      final isOn = widget.settings.activeDays.contains(dayNum);
                      return FilterChip(
                        label: Text(labels[idx], style: const TextStyle(fontSize: 12)),
                        selected: isOn,
                        selectedColor: IosPalette.accent.withOpacity(0.22),
                        checkmarkColor: IosPalette.accent,
                        onSelected: (sel) async {
                          setState(() {
                            if (sel) {
                              if (!widget.settings.activeDays.contains(dayNum)) {
                                widget.settings.activeDays.add(dayNum);
                              }
                            } else if (widget.settings.activeDays.length > 1) {
                              widget.settings.activeDays.remove(dayNum);
                            }
                          });
                          await StorageService.saveSettings(widget.settings);
                          widget.onSettingsChanged();
                        },
                      );
                    }),
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const IosIconBadge(icon: Icons.pan_tool_rounded, color: IosPalette.iosOrange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _editAutoPauseMinutes,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Auto-Pause Balas Manual',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: p.textPrimary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.settings.autoPauseOnManualReply
                                  ? 'Tahan bot ${widget.settings.autoPauseMinutes} menit setelah Anda membalas manual'
                                  : 'Nonaktif (ketuk untuk ubah durasi)',
                              style: TextStyle(fontSize: 12, color: p.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ),
                    CupertinoSwitch(
                      value: widget.settings.autoPauseOnManualReply,
                      activeTrackColor: IosPalette.accent,
                      onChanged: (val) async {
                        setState(() => widget.settings.autoPauseOnManualReply = val);
                        await StorageService.saveSettings(widget.settings);
                        widget.onSettingsChanged();
                      },
                    ),
                  ],
                ),
              ),
              IosListRow(
                icon: Icons.history_toggle_off_rounded,
                iconColor: IosPalette.iosBlue,
                title: 'Riwayat Kontak & Reset Jeda',
                subtitle: 'Database kontak sering WA (${widget.settings.welcomeCooldownDays >= 365 ? "12 Bulan" : widget.settings.welcomeCooldownDays >= 150 ? "5 Bulan" : "1 Bulan"})',
                onTap: _openCooldownHistorySheet,
              ),
            ],
          ),

          const IosSectionHeader('Backup & Pulihkan Data', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: Icons.cloud_upload_rounded,
                iconColor: IosPalette.accent,
                title: 'Ekspor Backup (JSON)',
                subtitle: 'Simpan pengaturan, kontak, kata kunci & menu ke Download',
                onTap: _exportBackup,
              ),
              IosListRow(
                icon: Icons.cloud_download_rounded,
                iconColor: IosPalette.iosBlue,
                title: 'Pulihkan dari Backup (JSON)',
                subtitle: 'Impor file backup untuk memulihkan semua aturan',
                onTap: _importBackup,
              ),
            ],
          ),

          const IosSectionHeader('Layanan & Sistem', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: widget.isNotificationPermissionGranted
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_rounded,
                iconColor: widget.isNotificationPermissionGranted
                    ? IosPalette.accent
                    : IosPalette.iosOrange,
                title: 'Akses Notifikasi',
                subtitle: widget.isNotificationPermissionGranted
                    ? 'Izin aktif & siap membalas'
                    : 'Ketuk untuk mengaktifkan izin Android',
                onTap: widget.onRequestPermission,
              ),
              IosListRow(
                icon: Icons.sensors_rounded,
                iconColor: IosPalette.iosBlue,
                title: 'Status Gateway Lokal',
                subtitle: '9Router (20128) & Webhook (8085)',
                onTap: () {
                  GlassmorphismModal.showAlertModal(
                    context: context,
                    title: 'Status Server Lokal',
                    message: '9Router AI Gateway aktif di port 20128 & Apache Webhook di port 8085.',
                  );
                },
              ),
            ],
          ),

          const IosSectionHeader('Tentang', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: Icons.info_rounded,
                iconColor: IosPalette.iosIndigo,
                title: 'Tentang MaoneAuto',
                subtitle: 'Informasi aplikasi, fitur, dan pengembang',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AboutScreen()),
                  );
                },
              ),
              IosListRow(
                icon: Icons.sell_rounded,
                iconColor: IosPalette.iosTeal,
                title: 'Versi Aplikasi',
                trailing: Text(
                  'v1.0.62',
                  style: TextStyle(
                    fontSize: 14,
                    color: p.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color previewBg;
  final Color previewCard;
  final Color previewText;
  final VoidCallback onTap;

  const _ThemeOptionCard({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.previewBg,
    required this.previewCard,
    required this.previewText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected
              ? IosPalette.accent.withOpacity(0.10)
              : p.secondarySurface.withOpacity(0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? IosPalette.accent : p.divider.withOpacity(0.5),
            width: isSelected ? 2 : 0.8,
          ),
        ),
        child: Column(
          children: [
            Container(
              height: 54,
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: previewBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.black.withOpacity(0.08), width: 0.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    height: 16,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: previewCard,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.centerLeft,
                    child: Container(
                      height: 4,
                      width: 44,
                      decoration: BoxDecoration(
                        color: previewText.withOpacity(0.65),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 10,
                    width: 48,
                    decoration: BoxDecoration(
                      color: IosPalette.accent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: isSelected ? IosPalette.accent : p.textSecondary,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? IosPalette.accent : p.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
