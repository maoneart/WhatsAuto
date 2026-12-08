import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Palet & komponen bergaya Apple / iOS dengan dukungan Dark & White (Light) Mode.
class IosPalette {
  final bool isDark;

  const IosPalette._(this.isDark);

  factory IosPalette.of(BuildContext context) {
    return IosPalette._(Theme.of(context).brightness == Brightness.dark);
  }

  Color get bg => isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
  Color get surface => isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  Color get secondarySurface => isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE5E5EA);
  Color get bubbleBg => isDark ? const Color(0xFF262629) : const Color(0xFFF2F2F7);
  Color get navBarBg => isDark
      ? const Color(0xFF161618).withOpacity(0.88)
      : const Color(0xFFF9F9FB).withOpacity(0.90);

  Color get textPrimary => isDark ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E);
  Color get textSecondary => isDark ? const Color(0xFF8E8E93) : const Color(0xFF6C6C70);
  Color get divider => isDark ? const Color(0xFF38383A) : const Color(0xFFD1D1D6);

  static const Color accent = Color(0xFF00A884);
  static const Color iosBlue = Color(0xFF007AFF);
  static const Color iosOrange = Color(0xFFFF9500);
  static const Color iosPurple = Color(0xFFAF52DE);
  static const Color iosTeal = Color(0xFF30B0C7);
  static const Color iosRed = Color(0xFFFF3B30);
  static const Color iosIndigo = Color(0xFF5856D6);
}

class IosTheme {
  static ThemeData buildTheme({required bool isDark}) {
    final bg = isDark ? const Color(0xFF000000) : const Color(0xFFF2F2F7);
    final surface = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    final textPrimary = isDark ? Colors.white : const Color(0xFF1C1C1E);

    return ThemeData(
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      primaryColor: IosPalette.accent,
      colorScheme: isDark
          ? ColorScheme.dark(
              primary: IosPalette.accent,
              secondary: IosPalette.accent,
              surface: surface,
            )
          : ColorScheme.light(
              primary: IosPalette.accent,
              secondary: IosPalette.accent,
              surface: surface,
            ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: isDark ? const Color(0xFF161618) : const Color(0xFFF9F9FB),
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
        ),
      ),
      dialogBackgroundColor: surface,
      useMaterial3: true,
    );
  }
}

/// Header section kecil bergaya iOS Settings.
class IosSectionHeader extends StatelessWidget {
  final String title;
  final EdgeInsetsGeometry padding;

  const IosSectionHeader(
    this.title, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    return Padding(
      padding: padding,
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          color: p.textSecondary,
        ),
      ),
    );
  }
}

/// Kartu grup iOS Inset Grouped dengan pembatas hairline 0.5px otomatis.
class IosGroupedCard extends StatelessWidget {
  final List<Widget> children;
  final double dividerIndent;

  const IosGroupedCard({
    super.key,
    required this.children,
    this.dividerIndent = 56,
  });

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    final items = <Widget>[];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          Divider(
            height: 0.5,
            thickness: 0.5,
            indent: dividerIndent,
            color: p.divider.withOpacity(p.isDark ? 0.8 : 0.65),
          ),
        );
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: p.isDark
            ? null
            : Border.all(color: Colors.black.withOpacity(0.04), width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: items,
      ),
    );
  }
}

/// Ikon squircle khas Apple Settings.
class IosIconBadge extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const IosIconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 30,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.58),
    );
  }
}

/// Baris daftar bergaya iOS Settings yang bersih dan tidak ramai.
class IosListRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const IosListRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = IosPalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              IosIconBadge(icon: icon, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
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
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    color: p.textSecondary.withOpacity(0.6),
                    size: 20,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
