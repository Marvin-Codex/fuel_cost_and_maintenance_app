// lib/core/app_theme.dart
// Design system: tokens, themes, and shared widgets.

import 'dart:math' as math;

import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Tokens
// ---------------------------------------------------------------------------

class AppSpace {
  static const double xs = 4, sm = 8, md = 12, lg = 16, xl = 24, xxl = 32;
}

class AppRadius {
  static const double sm = 12, md = 16, lg = 20, xl = 28;
}

class AppColors {
  static const brand = Color(0xFF0C5B55);
  static const brandDeep = Color(0xFF083F3B);
  static const brandOnDark = Color(0xFF4FD1C5);
  static const accent = Color(0xFFF2A62B);
  static const ok = Color(0xFF2E9E6B);
  static const warn = Color(0xFFF2A62B);
  static const danger = Color(0xFFD64545);
  static const lightBg = Color(0xFFF4F7F5);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightOutline = Color(0xFFE1E8E5);
  static const lightText = Color(0xFF10211E);
  static const lightMuted = Color(0xFF5B6B67);
  static const darkBg = Color(0xFF0B1311);
  static const darkSurface = Color(0xFF121D1A);
  static const darkOutline = Color(0xFF25352F);
  static const darkText = Color(0xFFE8F0ED);
  static const darkMuted = Color(0xFF9AAAA5);
}

const tabularFigures = [FontFeature.tabularFigures()];