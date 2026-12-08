import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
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
  Future<void> _setDarkMode(bool isDark) async {
    setState(() {
      widget.settings.isDarkMode = isDark;
    });
    appDarkModeNotifier.value = isDark;
    await StorageService.saveSettings(widget.settings);
    widget.onSettingsChanged();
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
          icon: Icon(CupertinoIcons.back, color: p.textPrimary),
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
                            icon: CupertinoIcons.sun_max_fill,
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
                            icon: CupertinoIcons.moon_fill,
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

          const IosSectionHeader('Layanan & Sistem', padding: EdgeInsets.fromLTRB(4, 22, 4, 8)),
          IosGroupedCard(
            children: [
              IosListRow(
                icon: widget.isNotificationPermissionGranted
                    ? CupertinoIcons.bell_fill
                    : CupertinoIcons.bell_slash_fill,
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
                icon: CupertinoIcons.antenna_radiowaves_left_right,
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
                icon: CupertinoIcons.info_circle_fill,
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
                icon: CupertinoIcons.tag_fill,
                iconColor: IosPalette.iosTeal,
                title: 'Versi Aplikasi',
                trailing: Text(
                  'v1.0.47',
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
