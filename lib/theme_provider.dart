import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode = false;
  String _accentName = 'indigo'; // 'indigo', 'charcoal', 'teal'

  bool get isDarkMode => _isDarkMode;
  String get accentName => _accentName;

  static String _normalizePalette(String raw) {
    switch (raw) {
      case 'charcoal':
      case 'orange':
        return 'charcoal';
      case 'teal':
      case 'green':
        return 'teal';
      case 'indigo':
      case 'blue':
      default:
        return 'indigo';
    }
  }

  Color get primaryColor {
    switch (_accentName) {
      case 'charcoal':
        return const Color(0xFFD97706); // Executive Gold
      case 'teal':
        return const Color(0xFF0F766E); // Deep Teal
      case 'indigo':
      default:
        return const Color(0xFF4F46E5); // Midnight Indigo
    }
  }

  Color get accentColor {
    switch (_accentName) {
      case 'charcoal':
        return const Color(0xFFF59E0B); // Warm Gold
      case 'teal':
        return const Color(0xFF14B8A6); // Mint Teal
      case 'indigo':
      default:
        return const Color(0xFF06B6D4); // Electric Cyan
    }
  }

  Color get headerColor {
    switch (_accentName) {
      case 'charcoal':
        return const Color(0xFF111827); // Executive Charcoal
      case 'teal':
        return const Color(0xFF0F766E); // Deep Teal
      case 'indigo':
      default:
        return const Color(0xFF0F172A); // Deep Navy
    }
  }

  Color get scaffoldBackgroundColor {
    if (!_isDarkMode) return const Color(0xFFF8FAFC);
    return _accentName == 'charcoal'
        ? const Color(0xFF111827)
        : const Color(0xFF0F172A);
  }

  Color get cardBackgroundColor {
    if (!_isDarkMode) return Colors.white;
    return _accentName == 'charcoal'
        ? const Color(0xFF1F2937)
        : const Color(0xFF1E293B);
  }

  Color get cardBorderColor =>
      _isDarkMode ? Colors.white12 : const Color(0xFFE2E8F0);

  Color get textColor =>
      _isDarkMode ? Colors.white : const Color(0xFF0F172A);

  Color get subTextColor =>
      _isDarkMode ? Colors.white70 : const Color(0xFF64748B);

  Color get scoreSuccessColor => const Color(0xFF10B981);
  Color get scoreWarningColor => const Color(0xFFF59E0B);
  Color get scoreDangerColor => const Color(0xFFEF4444);

  BoxDecoration softCardDecoration({double radius = 16}) {
    return BoxDecoration(
      color: cardBackgroundColor,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: cardBorderColor, width: 1),
    );
  }

  String get accentDisplayName {
    switch (_accentName) {
      case 'charcoal':
        return 'Executive Charcoal & Gold';
      case 'teal':
        return 'Deep Teal';
      case 'indigo':
      default:
        return 'Midnight Indigo & Cyan';
    }
  }

  static Future<ThemeProvider> create() async {
    final provider = ThemeProvider();
    await provider.loadFromPrefs();
    return provider;
  }

  Future<void> loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _isDarkMode = prefs.getBool('is_dark_mode') ?? false;
    _accentName =
        _normalizePalette(prefs.getString('accent_color') ?? 'indigo');
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_dark_mode', value);
    notifyListeners();
  }

  Future<void> setAccentColor(String name) async {
    final normalized = _normalizePalette(name);
    if (_accentName == normalized) return;
    _accentName = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('accent_color', normalized);
    notifyListeners();
  }

  ThemeData get themeData {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: primaryColor,
      brightness: _isDarkMode ? Brightness.dark : Brightness.light,
    );

    return ThemeData(
      colorScheme: baseScheme.copyWith(
        primary: primaryColor,
        secondary: accentColor,
        surface: cardBackgroundColor,
      ),
      useMaterial3: true,
      brightness: _isDarkMode ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: scaffoldBackgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: headerColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
        ),
      ),
      cardColor: cardBackgroundColor,
    );
  }
}

class AppThemeProvider extends InheritedNotifier<ThemeProvider> {
  const AppThemeProvider({
    super.key,
    required ThemeProvider themeProvider,
    required super.child,
  }) : super(notifier: themeProvider);

  static ThemeProvider of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<AppThemeProvider>()?.notifier;
    return provider ?? ThemeProvider();
  }
}
