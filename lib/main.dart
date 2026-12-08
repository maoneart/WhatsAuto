import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/main_navigation_screen.dart';
import 'services/storage_service.dart';
import 'theme/ios_theme.dart';

/// Notifier global untuk mengganti tema Dark / White secara instan.
final ValueNotifier<bool> appDarkModeNotifier = ValueNotifier<bool>(true);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await StorageService.initializeDefaultsIfNeeded();
  final settings = await StorageService.loadSettings();
  appDarkModeNotifier.value = settings.isDarkMode;

  _applySystemUiBoth(settings.isDarkMode);

  runApp(const WhatsAutoApp());
}

const MethodChannel _uiPlatformChannel = MethodChannel('com.maoneart.maoneauto/service');

void _applySystemUiBoth(bool isDark) {
  SystemChrome.setSystemUIOverlayStyle(buildSystemUiStyle(isDark));
  _uiPlatformChannel.invokeMethod('setSystemUiMode', {'isDark': isDark}).catchError((_) {});
}

SystemUiOverlayStyle buildSystemUiStyle(bool isDark) {
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: isDark ? const Color(0xFF161618) : const Color(0xFFF9F9FB),
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );
}

class WhatsAutoApp extends StatelessWidget {
  const WhatsAutoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: appDarkModeNotifier,
      builder: (context, isDark, _) {
        final overlayStyle = buildSystemUiStyle(isDark);
        _applySystemUiBoth(isDark);

        return MaterialApp(
          title: 'MaoneAuto',
          debugShowCheckedModeBanner: false,
          theme: IosTheme.buildTheme(isDark: false),
          darkTheme: IosTheme.buildTheme(isDark: true),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          builder: (context, child) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const MainNavigationScreen(),
        );
      },
    );
  }
}
