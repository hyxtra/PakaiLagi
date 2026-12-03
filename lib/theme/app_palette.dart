import 'package:flutter/material.dart';

import '../models/item.dart' show ItemStatus;

/// Palet warna semantik PakaiLagi. Dipasang sebagai [ThemeExtension] agar
/// setiap screen bisa membaca warna yang sama untuk mode terang & gelap:
///   final p = Theme.of(context).extension<AppPalette>()!;
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textMuted,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.accentText,
    required this.danger,
    required this.onDanger,
    required this.bubbleMine,
    required this.bubbleTheirs,
    required this.statusAvailable,
    required this.statusReserved,
    required this.statusCompleted,
  });

  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textMuted;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color accent;

  /// Warna teks/ikon di atas [accent] (tombol oranye).
  final Color onAccent;
  final Color accentText;
  final Color danger;

  /// Warna teks/ikon di atas [danger] (tombol Hapus).
  final Color onDanger;
  final Color bubbleMine;
  final Color bubbleTheirs;

  /// Warna teks badge status di atas latar tint 14% dari warna itu sendiri.
  final Color statusAvailable;
  final Color statusReserved;
  final Color statusCompleted;

  // KONTRAS (WCAG 2.1 AA, minimal 4,5:1 untuk teks biasa). Angka di komentar
  // dihitung dengan rumus relative luminance WCAG.

  static const light = AppPalette(
    bg: Color(0xFFF8F9FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF3F4F6),
    border: Color(0xFFE5E7EB),
    text: Color(0xFF111827), // 16,3:1 di atas putih
    textMuted: Color(0xFF5B6472), // 5,67:1 di atas bg
    primary: Color(0xFFC2410C), // 5,18:1 dengan teks putih
    primarySoft: Color(0xFFFDECE6), // peach
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFFF25C2A), // coral cerah: hanya untuk isian dekoratif
    onAccent: Color(0xFF111827), // 5,36:1 di atas coral
    accentText: Color(0xFF9A3412),
    danger: Color(0xFFC0392B),
    onDanger: Color(0xFFFFFFFF), // 5,44:1
    bubbleMine: Color(0xFFC2410C),
    bubbleTheirs: Color(0xFFFFFFFF),
    statusAvailable: Color(0xFF9A3412), // 5,84:1 di atas tint 14%
    statusReserved: Color(0xFF8A5A00), // 4,86:1
    statusCompleted: Color(0xFF4B5563), // 6,11:1
  );

  static const dark = AppPalette(
    bg: Color(0xFF0F1115),
    surface: Color(0xFF181B20),
    surfaceAlt: Color(0xFF22262D),
    border: Color(0xFF2E333B),
    text: Color(0xFFF3F4F6),
    textMuted: Color(0xFF9CA3AF), // 6,8:1 di atas surface
    primary: Color(0xFFFF7A45), // 6,68:1 di atas surface
    primarySoft: Color(0xFF3A2218),
    onPrimary: Color(0xFF111827), // 6,86:1 di atas primary
    accent: Color(0xFFF25C2A),
    onAccent: Color(0xFF111827),
    accentText: Color(0xFFFF9A70), // 8,31:1
    danger: Color(0xFFFF8A80),
    onDanger: Color(0xFF111827), // 8,28:1
    bubbleMine: Color(0xFF9A3412), // 7,31:1 dengan teks putih
    bubbleTheirs: Color(0xFF22262D),
    statusAvailable: Color(0xFFFF7A45),
    statusReserved: Color(0xFFE0A63C),
    statusCompleted: Color(0xFF9CA3AF),
  );

  /// Warna badge untuk status barang.
  Color statusColor(ItemStatus status) => switch (status) {
        ItemStatus.available => statusAvailable,
        ItemStatus.reserved => statusReserved,
        ItemStatus.completed => statusCompleted,
      };

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? text,
    Color? textMuted,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? accent,
    Color? onAccent,
    Color? accentText,
    Color? danger,
    Color? onDanger,
    Color? bubbleMine,
    Color? bubbleTheirs,
    Color? statusAvailable,
    Color? statusReserved,
    Color? statusCompleted,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentText: accentText ?? this.accentText,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      bubbleMine: bubbleMine ?? this.bubbleMine,
      bubbleTheirs: bubbleTheirs ?? this.bubbleTheirs,
      statusAvailable: statusAvailable ?? this.statusAvailable,
      statusReserved: statusReserved ?? this.statusReserved,
      statusCompleted: statusCompleted ?? this.statusCompleted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      border: Color.lerp(border, other.border, t)!,
      text: Color.lerp(text, other.text, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentText: Color.lerp(accentText, other.accentText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      bubbleMine: Color.lerp(bubbleMine, other.bubbleMine, t)!,
      bubbleTheirs: Color.lerp(bubbleTheirs, other.bubbleTheirs, t)!,
      statusAvailable: Color.lerp(statusAvailable, other.statusAvailable, t)!,
      statusReserved: Color.lerp(statusReserved, other.statusReserved, t)!,
      statusCompleted: Color.lerp(statusCompleted, other.statusCompleted, t)!,
    );
  }
}

/// Shortcut ekstensi: `context.palette`
extension PaletteX on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
}
