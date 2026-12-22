import 'package:material_ui/material_ui.dart';

abstract final class DuePalette {
  static const background = Color(0xfff8fafc);
  static const surface = Color(0xffffffff);
  static const border = Color(0xffe2e8f0);
  static const text = Color(0xff0f172a);
  static const muted = Color(0xff64748b);
  static const faint = Color(0xff94a3b8);
  static const primary = Color(0xff1d4ed8);
  static const primarySoft = Color(0xffeff6ff);
  static const warning = Color(0xffc77724);
  static const warningSoft = Color(0xfffff7ed);
  static const danger = Color(0xffc94b4b);
  static const dangerSoft = Color(0xfffef2f2);
  static const success = Color(0xff21836b);
  static const successSoft = Color(0xffecfdf5);
}

abstract final class DueTheme {
  static ThemeData get light => ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: DuePalette.primary,
      primary: DuePalette.primary,
      surface: DuePalette.surface,
    ),
    scaffoldBackgroundColor: DuePalette.background,
    useMaterial3: true,
    fontFamily: 'Noto Sans JP',
    dividerColor: DuePalette.border,
    appBarTheme: const AppBarTheme(
      backgroundColor: DuePalette.surface,
      foregroundColor: DuePalette.text,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: DuePalette.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: DuePalette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: DuePalette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: DuePalette.primary, width: 1.4),
      ),
    ),
  );
}
