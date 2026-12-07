import 'package:flutter/material.dart';

class AppTheme {
  static const voidInk = Color(0xFF160D24);
  static const voidPlum = Color(0xFF30164D);
  static const fallbackSeed = Color(0xFF54258A);
  static const voidLavender = Color(0xFFB88BE8);
  static const voidMist = Color(0xFFEBDDFA);
  static const voidPaper = Color(0xFFFBF8FF);

  static String dayLabel(BuildContext context, DateTime date, DateTime now) {
    if (DateUtils.isSameDay(date, now)) return 'Hari ini';
    if (DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day + 1))) {
      return 'Besok';
    }
    return MaterialLocalizations.of(context).formatShortDate(date);
  }

  static String timeLabel(BuildContext context, DateTime date) =>
      MaterialLocalizations.of(context).formatTimeOfDay(
          TimeOfDay.fromDateTime(date),
          alwaysUse24HourFormat: true);

  static ThemeData light(Color? systemAccent) {
    final colors =
        ColorScheme.fromSeed(seedColor: systemAccent ?? fallbackSeed);
    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      fontFamily: 'Plus Jakarta Sans',
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
          backgroundColor: colors.surface, scrolledUnderElevation: 0),
      bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: colors.surfaceContainerLow, showDragHandle: true),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: DividerThemeData(
          color: colors.outlineVariant, thickness: 1, space: 1),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHighest,
        border: const UnderlineInputBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(12))),
        focusedBorder: UnderlineInputBorder(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            borderSide: BorderSide(color: colors.primary, width: 2)),
      ),
    );
  }
}
