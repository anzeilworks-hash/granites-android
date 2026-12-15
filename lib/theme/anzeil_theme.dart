import 'package:flutter/material.dart';

class AnzeilColors {
  static const ink = Color(0xFF0B0B0B);
  static const cardDark = Color(0xFF141413);
  static const surfaceDark = Color(0xFF1C1D1F);
  static const graphite = Color(0xFF2A2A28);
  static const signal = Color(0xFFFF6A13);
  static const signalAccessibleLight = Color(0xFFB84300); // >5.2:1 on white/chalk
  static const chalk = Color(0xFFF7F6F2);
  static const stone = Color(0xFFD9D6CF);
  static const mutedDark = Color(0xFFA1A19A);
  static const mutedLight = Color(0xFF57564F);
  static const green = Color(0xFF22C55E);
  static const greenAccessibleLight = Color(0xFF15803D); // >5.1:1 on white
  static const amber = Color(0xFFF59E0B);
  static const amberAccessibleLight = Color(0xFF92400E); // >7.0:1 on white
  static const red = Color(0xFFEF4444);
  static const redAccessibleLight = Color(0xFFB91C1C); // >6.4:1 on white

  static bool _isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color muted(BuildContext context) =>
      _isDark(context) ? mutedDark : mutedLight;

  static Color signalText(BuildContext context) =>
      _isDark(context) ? signal : signalAccessibleLight;

  static Color greenText(BuildContext context) =>
      _isDark(context) ? green : greenAccessibleLight;

  static Color amberText(BuildContext context) =>
      _isDark(context) ? amber : amberAccessibleLight;

  static Color redText(BuildContext context) =>
      _isDark(context) ? red : redAccessibleLight;
}

ThemeData buildAnzeilDarkTheme() {
  return ThemeData.dark().copyWith(
    scaffoldBackgroundColor: AnzeilColors.ink,
    cardColor: AnzeilColors.cardDark,
    dividerColor: AnzeilColors.graphite,
    colorScheme: const ColorScheme.dark(
      primary: AnzeilColors.signal,
      onPrimary: AnzeilColors.ink,
      secondary: AnzeilColors.signal,
      surface: AnzeilColors.cardDark,
      onSurface: AnzeilColors.chalk,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AnzeilColors.surfaceDark,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.graphite),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.graphite),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.signal, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
  );
}

ThemeData buildAnzeilLightTheme() {
  return ThemeData.light().copyWith(
    scaffoldBackgroundColor: AnzeilColors.chalk,
    cardColor: Colors.white,
    dividerColor: AnzeilColors.stone,
    colorScheme: const ColorScheme.light(
      primary: AnzeilColors.signal,
      onPrimary: AnzeilColors.ink,
      secondary: AnzeilColors.signalAccessibleLight,
      surface: Colors.white,
      onSurface: AnzeilColors.ink,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFEFEDE6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.stone),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.stone),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AnzeilColors.signalAccessibleLight, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
  );
}

/// Formats numbers using the Indian numbering system (#,##,###.##).
String formatInr(num? value, {bool withSymbol = true}) {
  final n = (value ?? 0).toDouble();
  final neg = n < 0;
  final absVal = n.abs();
  final fixed = absVal == absVal.roundToDouble()
      ? absVal.toStringAsFixed(0)
      : absVal.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  String grouped;
  if (whole.length > 3) {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final chunks = <String>[];
    while (rest.length > 2) {
      chunks.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) chunks.insert(0, rest);
    grouped = '${chunks.join(',')},$last3';
  } else {
    grouped = whole;
  }
  final dec = parts.length > 1 ? '.${parts[1]}' : '';
  return '${neg ? '-' : ''}${withSymbol ? '₹' : ''}$grouped$dec';
}

String formatInrCompact(num? value) {
  final n = (value ?? 0).toDouble();
  final absVal = n.abs();
  final sign = n < 0 ? '-' : '';
  if (absVal >= 10000000) {
    return '$sign₹${(absVal / 10000000).toStringAsFixed(2)}Cr';
  }
  if (absVal >= 100000) {
    return '$sign₹${(absVal / 100000).toStringAsFixed(2)}L';
  }
  if (absVal >= 1000) {
    return '$sign₹${(absVal / 1000).toStringAsFixed(1)}K';
  }
  return formatInr(n);
}
