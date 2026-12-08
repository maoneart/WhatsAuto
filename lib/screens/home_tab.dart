import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import '../widgets/glassmorphism_modal.dart';
import 'ai_reply_screen.dart';
import 'diagnostic_log_screen.dart';
import 'keyword_reply_list_screen.dart';
import 'menu_reply_screen.dart';
import 'settings_screen.dart';
import 'spreadsheet_sync_screen.dart';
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
    this.isListenerConnected = false,
    this.onRequestPermission,
    this.onOpenAppDetails,
    this.onRebindService,
  });

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  void _toggleAutoReply(bool val) async {
    if (val && (!widget.isNotificationPermissionGranted || !widget.isListenerConnected)) {
      widget.onRequestPermission?.call();
    }
    setState(() {
      widget.settings.isAutoReplyEnabled = val;
    });
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
  }

  void _editDefaultReply() async {
    final result = await GlassmorphismModal.showInputModal(
      context: context,
      title: 'Edit Balasan Default',
      subtitle: 'Pesan ini dikirim jika chat masuk di luar kata kunci terdaftar.',
      initialValue: widget.settings.defaultReply,
      hintText: 'Tulis pesan balasan default...',
      icon: CupertinoIcons.chat_bubble_text,
    );

    if (result != null && result.isNotEmpty) {
      setState(() {
        widget.settings.defaultReply = result;
      });
      await StorageService.saveSettings(widget.settings);
      widget.onSettingsChanged();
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
    final p = IosPalette.of(context);
    final isEnabled = widget.settings.isAutoReplyEnabled;
    final hasIssue = !widget.isNotificationPermissionGranted || !widget.isListenerConnected;

    final statusColor = !widget.isNotificationPermissionGranted
        ? IosPalette.iosOrange
        : (!widget.isListenerConnected
            ? IosPalette.iosOrange
            : (isEnabled ? IosPalette.accent : p.textSecondary));

    final statusText = !widget.isNotificationPermissionGranted
        ? 'Izin Notifikasi Belum Aktif'
        : (!widget.isListenerConnected
            ? 'Layanan Belum Terhubung'
            : (isEnabled ? 'Aktif' : 'Dijeda'));

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MaoneAuto',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 24,
                color: p.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12,
                    color: statusColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(CupertinoIcons.chat_bubble_2, color: p.textPrimary, size: 22),
            tooltip: 'Simulator Chat',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TestReplySimulatorScreen()),
              );
            },
          ),
          IconButton(
            icon: Icon(CupertinoIcons.gear, color: p.textPrimary, size: 22),
            tooltip: 'Pengaturan',
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (hasIssue) ...[
            _buildPermissionBanner(p),
            const SizedBox(height: 16),
          ],

          // 1. Master Switch
          IosGroupedCard(
            dividerIndent: 0,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    IosIconBadge(
                      icon: isEnabled
                          ? CupertinoIcons.bolt_fill
                          : CupertinoIcons.pause_fill,
                      color: isEnabled ? IosPalette.accent : p.textSecondary,
                      size: 36,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Balasan Otomatis',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEnabled
                                ? 'Merespons pesan WhatsApp masuk'
                                : 'Layanan sedang dimatikan',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: isEnabled,
                      activeTrackColor: IosPalette.accent,
                      onChanged: _toggleAutoReply,
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 2. Balasan Default
          const IosSectionHeader('Balasan Default', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            dividerIndent: 16,
            children: [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: p.bubbleBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        widget.settings.defaultReply,
                        style: TextStyle(
                          fontSize: 14,
                          color: p.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _editDefaultReply,
                        icon: const Icon(CupertinoIcons.pencil, size: 15),
                        label: const Text(
                          'Ubah Pesan',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        style: TextButton.styleFrom(
                          foregroundColor: IosPalette.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Hanya Balas Kata Kunci',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.settings.onlyReplyKeywords
                                ? 'Abaikan pesan yang tidak cocok kata kunci'
                                : 'Balas semua pesan dengan teks default',
                            style: TextStyle(fontSize: 12, color: p.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CupertinoSwitch(
                      value: widget.settings.onlyReplyKeywords,
                      activeTrackColor: IosPalette.accent,
                      onChanged: (val) async {
                        setState(() {
                          widget.settings.onlyReplyKeywords = val;
                        });
                        await StorageService.saveSettings(widget.settings);
                        widget.onSettingsChanged();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          // 3. Akses Cepat (Grid 2x2 Minimalis)
          const IosSectionHeader('Modul Utama', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          GridView.count(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.45,
            children: [
              _QuickModuleTile(
                title: 'Kata Kunci',
                subtitle: 'Aturan & impor CSV',
                icon: CupertinoIcons.tag_fill,
                color: IosPalette.iosOrange,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const KeywordReplyListScreen()),
                ),
              ),
              _QuickModuleTile(
                title: 'Menu Balas',
                subtitle: 'Katalog pohon angka',
                icon: CupertinoIcons.list_bullet_indent,
                color: IosPalette.accent,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MenuReplyScreen()),
                ),
              ),
              _QuickModuleTile(
                title: 'Balasan AI',
                subtitle: '9Router & Gemini',
                icon: CupertinoIcons.sparkles,
                color: IosPalette.iosPurple,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AiReplyScreen()),
                ),
              ),
              _QuickModuleTile(
                title: 'Google Sheets',
                subtitle: 'Sinkronisasi tabel',
                icon: CupertinoIcons.table_fill,
                color: IosPalette.iosBlue,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SpreadsheetSyncScreen()),
                ),
              ),
            ],
          ),

          // 4. Pengujian & Diagnostik (1 Grup Bersih)
          const IosSectionHeader('Uji & Diagnostik', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.chat_bubble_2_fill,
                iconColor: IosPalette.accent,
                title: 'Tanggapan Uji',
                subtitle: 'Simulasi alur menu dan kata kunci',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TestReplySimulatorScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.waveform_path_ecg,
                iconColor: IosPalette.iosBlue,
                title: 'Live Monitor & Log',
                subtitle: 'Pantau pesan masuk secara real-time',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DiagnosticLogScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionBanner(IosPalette p) {
    final isPermMissing = !widget.isNotificationPermissionGranted;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: IosPalette.iosOrange.withOpacity(p.isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: IosPalette.iosOrange.withOpacity(0.35), width: 0.8),
      ),
      child: Row(
        children: [
          const Icon(
            CupertinoIcons.exclamationmark_triangle_fill,
            color: IosPalette.iosOrange,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPermMissing
                      ? 'Izin Notifikasi Diperlukan'
                      : 'Layanan Listener Terputus',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isPermMissing
                      ? 'Aktifkan akses notifikasi agar bot dapat membalas.'
                      : 'Ketuk Pulihkan untuk menyambungkan ulang.',
                  style: TextStyle(fontSize: 12, color: p.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: isPermMissing
                ? widget.onRequestPermission
                : widget.onRebindService,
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

class _QuickModuleTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickModuleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: p.isDark
                ? null
                : Border.all(color: Colors.black.withOpacity(0.04), width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IosIconBadge(icon: icon, color: color, size: 32),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
