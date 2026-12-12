// lib/core/app_theme.dart
//
// Design system for the Fuel & Maintenance app: tokens, light/dark themes and
// a few shared widgets. Written for Flutter 3.22 / Dart 3.4 (Material 3).
//
// Wire-up in main.dart:
//   MaterialApp(
//     theme: AppTheme.light(),
//     darkTheme: AppTheme.dark(),
//     themeMode: ThemeMode.system,
//     ...
//   )
//
// Font: bundle Inter as an asset (no runtime download, the app is offline-first):
//   flutter:
//     fonts:
//       - family: Inter
//         fonts:
//           - asset: assets/fonts/Inter-Regular.ttf
//           - asset: assets/fonts/Inter-SemiBold.ttf
//             weight: 600
//           - asset: assets/fonts/Inter-Bold.ttf
//             weight: 700
// If the font is missing, Flutter silently falls back to the system font.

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
  // Brand: deep teal (keeps your current seed) + amber as the "fuel light".
  static const brand = Color(0xFF0C5B55);
  static const brandDeep = Color(0xFF083F3B);
  static const brandOnDark = Color(0xFF4FD1C5);
  static const accent = Color(0xFFF2A62B);

  // Status colours: used only for status, never decoration.
  static const ok = Color(0xFF2E9E6B);
  static const warn = Color(0xFFF2A62B);
  static const danger = Color(0xFFD64545);

  // Light surfaces
  static const lightBg = Color(0xFFF4F7F5);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightOutline = Color(0xFFE1E8E5);
  static const lightText = Color(0xFF10211E);
  static const lightMuted = Color(0xFF5B6B67);

  // Dark surfaces (dashboard at night)
  static const darkBg = Color(0xFF0B1311);
  static const darkSurface = Color(0xFF121D1A);
  static const darkOutline = Color(0xFF25352F);
  static const darkText = Color(0xFFE8F0ED);
  static const darkMuted = Color(0xFF9AAAA5);
}

/// Use for every figure (litres, UGX, km) so columns do not jitter.
const tabularFigures = [FontFeature.tabularFigures()];

// ---------------------------------------------------------------------------
// Theme
// ---------------------------------------------------------------------------

class AppTheme {
  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final bg = dark ? AppColors.darkBg : AppColors.lightBg;
    final surface = dark ? AppColors.darkSurface : AppColors.lightSurface;
    final outline = dark ? AppColors.darkOutline : AppColors.lightOutline;
    final text = dark ? AppColors.darkText : AppColors.lightText;
    final muted = dark ? AppColors.darkMuted : AppColors.lightMuted;
    final primary = dark ? AppColors.brandOnDark : AppColors.brand;

    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: b,
    ).copyWith(
      primary: primary,
      onPrimary: dark ? AppColors.darkBg : Colors.white,
      secondary: AppColors.accent,
      surface: surface,
      onSurface: text,
      outline: muted,
      outlineVariant: outline,
      error: AppColors.danger,
    );

    final base = ThemeData(brightness: b, useMaterial3: true);
    final textTheme = base.textTheme
        .apply(fontFamily: 'Inter', bodyColor: text, displayColor: text)
        .copyWith(
          headlineMedium: const TextStyle(
              fontSize: 26, fontWeight: FontWeight.w700, height: 1.2),
          headlineSmall: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              fontFeatures: tabularFigures),
          titleLarge: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          titleMedium:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        );

    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: BorderSide(color: c, width: w),
        );

    return base.copyWith(
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: AppSpace.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: outline),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
      ),
      dividerTheme: DividerThemeData(color: outline, space: 1),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: primary.withOpacity(dark ? 0.22 : 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(
            fontSize: 12,
            fontWeight:
                s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? primary : muted,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: 14),
        border: border(outline),
        enabledBorder: border(outline),
        focusedBorder: border(primary, 2),
        errorBorder: border(AppColors.danger),
        focusedErrorBorder: border(AppColors.danger, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 50),
          side: BorderSide(color: outline),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.xl)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared widgets
// ---------------------------------------------------------------------------

/// Standard surface. Use instead of ad-hoc Containers.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(AppSpace.lg),
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: color ?? scheme.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Replaces `_MetricCard`. The value scales down instead of overflowing.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.tint,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = tint ?? scheme.primary;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withOpacity(0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: AppSpace.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: Theme.of(context).textTheme.headlineSmall),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.outline),
          ),
        ],
      ),
    );
  }
}

/// Gradient summary card at the top of the dashboard.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.caption,
    this.trailing,
  });

  final String eyebrow; // e.g. "Fuel cost this month"
  final String title; // e.g. "UGX 482,000"
  final String caption; // e.g. "3 vehicles tracked"
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(AppSpace.xl),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.xl),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.brand, AppColors.brandDeep],
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(eyebrow,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: AppSpace.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w700,
                            fontFeatures: tabularFigures)),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(caption,
                      style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: AppSpace.lg),
              trailing!,
            ],
          ],
        ),
      );
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(
            top: AppSpace.xl, bottom: AppSpace.md),
        child: Row(
          children: [
            Expanded(
                child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
            if (action != null) action!,
          ],
        ),
      );
}

enum SyncState { synced, syncing, pending, offline }

/// Small status pill for the app bar. Colour is never the only signal:
/// the label always says what is happening.
class SyncPill extends StatelessWidget {
  const SyncPill({super.key, required this.state, this.pendingCount = 0});
  final SyncState state;
  final int pendingCount;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (state) {
      SyncState.synced => ('Synced', AppColors.ok),
      SyncState.syncing => ('Syncing', AppColors.accent),
      SyncState.pending => ('$pendingCount pending', AppColors.accent),
      SyncState.offline => ('Offline', Theme.of(context).colorScheme.outline),
    };
    return Semantics(
      liveRegion: true,
      label: 'Sync status: $label',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w600, color: color)),
        ]),
      ),
    );
  }
}

/// Fuel-level / efficiency ring. `value` is 0..1.
class GaugeRing extends StatelessWidget {
  const GaugeRing({
    super.key,
    required this.value,
    required this.centerText,
    this.size = 84,
    this.color,
    this.onDark = false,
  });

  final double value;
  final String centerText;
  final double size;
  final Color? color;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final track = onDark ? Colors.white24 : scheme.outlineVariant;
    final arc = color ?? (onDark ? Colors.white : scheme.primary);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => CustomPaint(
          painter: _RingPainter(v, track, arc),
          child: Center(
            child: Text(centerText,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: size * 0.2,
                    fontFeatures: tabularFigures,
                    color: onDark ? Colors.white : scheme.onSurface)),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.track, this.color);
  final double value;
  final Color track;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.12;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, paint..color = track);
    canvas.drawArc(rect, start, sweep * value, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.track != track || old.color != color;
}
