import 'package:flutter/material.dart';

/// Palet warna fresh & modern.
///
/// Primary: vibrant teal-mint untuk kesan segar dan profesional.
/// Accent: coral untuk CTA dan highlight.
/// Tambah gradient helper untuk hero section.
class AppColors {
  AppColors._();

  // ─── Primary (Vibrant Teal-Mint) ─────────────────────────────────
  static const Color primary = Color(0xFF00BFA5); // Teal A700, lebih bright
  static const Color primaryDark = Color(0xFF008E76);
  static const Color primaryLight = Color(0xFF5DF2D6);
  static const Color primarySurface = Color(0xFFE0F7F4);

  // ─── Accent / Secondary (Coral / Sunset) ─────────────────────────
  static const Color accent = Color(0xFFFF6E6E); // Coral
  static const Color accentDark = Color(0xFFE53E3E);
  static const Color accentLight = Color(0xFFFFB4B4);

  // ─── Status ──────────────────────────────────────────────────────
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // ─── Surface (light) ─────────────────────────────────────────────
  static const Color background = Color(0xFFF7FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFEEF2F5);
  static const Color border = Color(0xFFE2E8F0);

  // ─── Text ────────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textHint = Color(0xFF94A3B8);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // ─── Surface (dark) ──────────────────────────────────────────────
  static const Color backgroundDark = Color(0xFF0F172A);
  static const Color surfaceDark = Color(0xFF1E293B);
  static const Color borderDark = Color(0xFF334155);
  static const Color textPrimaryDark = Color(0xFFF1F5F9);
  static const Color textSecondaryDark = Color(0xFF94A3B8);

  // ─── Gradients (untuk hero section, splash, banner) ──────────────
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF00BFA5), Color(0xFF008E76)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient freshGradient = LinearGradient(
    colors: [Color(0xFF26D0CE), Color(0xFF1A8990)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Sunset-coral gradient untuk hero sukses / CTA.
  static const LinearGradient sunsetGradient = LinearGradient(
    colors: [Color(0xFFFF9A6B), Color(0xFFFF6E6E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Splash gradient — teal yang lebih dalam.
  static const LinearGradient splashGradient = LinearGradient(
    colors: [Color(0xFF00BFA5), Color(0xFF006A5A)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
