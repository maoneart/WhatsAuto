import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../services/storage_service.dart';
import '../theme/ios_theme.dart';
import 'about_screen.dart';
import 'ai_reply_screen.dart';
import 'keyword_reply_list_screen.dart';
import 'menu_reply_screen.dart';
import 'quick_notes_screen.dart';
import 'settings_screen.dart';
import 'spreadsheet_sync_screen.dart';
import 'test_reply_simulator_screen.dart';
import 'webhook_server_screen.dart';
import 'welcome_message_screen.dart';

class ToolsTab extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onSettingsChanged;
  final bool isNotificationPermissionGranted;
  final VoidCallback? onRequestPermission;
  final VoidCallback? onOpenAppDetails;
  final VoidCallback? onRebindService;

  const ToolsTab({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    this.isNotificationPermissionGranted = true,
    this.onRequestPermission,
    this.onOpenAppDetails,
    this.onRebindService,
  });

  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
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

  void _showSupportedAppsModal(BuildContext context) {
    final supported = Map<String, bool>.from(widget.settings.supportedApps);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final p = IosPalette.of(ctx);
          return BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: p.surface.withOpacity(p.isDark ? 0.95 : 0.97),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: p.divider.withOpacity(0.5),
                    width: 0.8,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: IosPalette.accent.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        CupertinoIcons.app_badge,
                        color: IosPalette.accent,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Aplikasi yang Didukung',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pilih aplikasi pesan yang ingin dibalas otomatis:',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: p.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    _buildAppSwitchRow(p, 'WhatsApp', supported, setModalState),
                    _buildAppSwitchRow(p, 'WhatsApp Business', supported, setModalState),
                    _buildAppSwitchRow(p, 'Telegram', supported, setModalState),
                    _buildAppSwitchRow(p, 'Messenger', supported, setModalState),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: p.divider),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                'Batal',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: ElevatedButton(
                              onPressed: () async {
                                widget.settings.supportedApps = supported;
                                await StorageService.saveSettings(widget.settings);
                                widget.onSettingsChanged();
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: IosPalette.accent,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Simpan',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppSwitchRow(
    IosPalette p,
    String appName,
    Map<String, bool> supported,
    StateSetter setModalState,
  ) {
    final active = supported[appName] ?? false;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            appName,
            style: TextStyle(
              color: p.textPrimary,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
          CupertinoSwitch(
            value: active,
            activeTrackColor: IosPalette.accent,
            onChanged: (val) => setModalState(() => supported[appName] = val),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    final activeAppsCount = widget.settings.supportedApps.values.where((v) => v).length;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        titleSpacing: 16,
        title: Text(
          'Alat',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 24,
            color: p.textPrimary,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(CupertinoIcons.gear, color: p.textPrimary, size: 22),
            tooltip: 'Pengaturan',
            onPressed: _openSettings,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const IosSectionHeader('Otomasi & AI', padding: EdgeInsets.fromLTRB(4, 8, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.tag_fill,
                iconColor: IosPalette.iosOrange,
                title: 'Kata Kunci',
                subtitle: 'Aturan balasan & impor/ekspor CSV',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const KeywordReplyListScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.sparkles,
                iconColor: IosPalette.iosPurple,
                title: 'Balasan AI',
                subtitle: '9Router lokal & Gemini Cloud',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AiReplyScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.list_bullet_indent,
                iconColor: IosPalette.accent,
                title: 'Menu Balas',
                subtitle: 'Pohon menu opsi bertingkat',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MenuReplyScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.table_fill,
                iconColor: IosPalette.iosBlue,
                title: 'Lembar Kerja (Sheets)',
                subtitle: 'Sinkronisasi Google Spreadsheet',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SpreadsheetSyncScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.hand_raised_fill,
                iconColor: IosPalette.iosTeal,
                title: 'Pesan Sambutan',
                subtitle: 'Sapaan otomatis chat pertama',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WelcomeMessageScreen()),
                ),
              ),
            ],
          ),

          const IosSectionHeader('Pengembang & Utilitas', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.app_badge_fill,
                iconColor: IosPalette.accent,
                title: 'Aplikasi Terhubung',
                subtitle: '$activeAppsCount aplikasi pesan aktif',
                onTap: () => _showSupportedAppsModal(context),
              ),
              IosListRow(
                icon: CupertinoIcons.globe,
                iconColor: IosPalette.iosIndigo,
                title: 'Webhook Server',
                subtitle: 'Integrasi HTTP backend port 8085',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const WebhookServerScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.chat_bubble_2_fill,
                iconColor: IosPalette.iosBlue,
                title: 'Tanggapan Uji',
                subtitle: 'Simulator chat interaktif',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TestReplySimulatorScreen()),
                ),
              ),
              IosListRow(
                icon: CupertinoIcons.doc_text_fill,
                iconColor: IosPalette.iosOrange,
                title: 'Catatan Cepat',
                subtitle: 'Template & memo pesan bisnis',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const QuickNotesScreen()),
                ),
              ),
            ],
          ),

          const IosSectionHeader('Pengaturan & Info', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: CupertinoIcons.gear_alt_fill,
                iconColor: const Color(0xFF636366),
                title: 'Pengaturan',
                subtitle: 'Tema Dark / White, Izin & Tentang',
                onTap: _openSettings,
              ),
              IosListRow(
                icon: CupertinoIcons.info_circle_fill,
                iconColor: IosPalette.iosBlue,
                title: 'Tentang Aplikasi',
                subtitle: 'MaoneAuto v1.0.47',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
