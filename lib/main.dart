import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/main_navigation_screen.dart';
import 'services/storage_service.dart';
import 'theme/ios_theme.dart';

/// Notifier global untuk mengganti tema Dark / White secara instan.
final ValueNotifier<bool> appDarkModeNotifier = ValueNotifier<bool>(true);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inisialisasi awal pengaturan, aturan kata kunci bawaan (hay & menu), dan pohon menu
  await StorageService.initializeDefaultsIfNeeded();
  final settings = await StorageService.loadSettings();
  appDarkModeNotifier.value = settings.isDarkMode;

  _applySystemUiStyle(settings.isDarkMode);

  runApp(const WhatsAutoApp());
}

void _applySystemUiStyle(bool isDark) {
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: isDark ? const Color(0xFF161618) : const Color(0xFFF9F9FB),
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    ),
  );
}

class WhatsAutoApp extends StatelessWidget {
  const WhatsAutoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: appDarkModeNotifier,
      builder: (context, isDark, _) {
        _applySystemUiStyle(isDark);
        return MaterialApp(
          title: 'MaoneAuto',
          debugShowCheckedModeBanner: false,
          theme: IosTheme.buildTheme(isDark: false),
          darkTheme: IosTheme.buildTheme(isDark: true),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          home: const MainNavigationScreen(),
        );
      },
    );
  }
}
