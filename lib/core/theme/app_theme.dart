import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 主题：Material 3 + 低饱和「墨蓝」种子色。
///
/// 设计取向——
/// * 浅色是带一点暖调的纸感底色，卡片纯白，靠 1px 描边分层而不是重阴影；
/// * 深色是冷调近黑，卡片微微提亮，避免纯黑 + 纯白的刺眼组合；
/// * 圆角克制在 16–24，按钮统一 52 高，保证手指命中区。
class AppTheme {
  AppTheme._();

  static const Color seed = Color(0xFF1E4B5E);

  /// 品牌渐变（头图 / 空状态用）。
  static const List<Color> brandGradient = [
    Color(0xFF1B4B5E),
    Color(0xFF2F6E7A),
  ];

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    ).copyWith(
      primary: const Color(0xFF1C4B5D),
      onPrimary: Colors.white,
      surface: const Color(0xFFF6F6F3),
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFFBFBF8),
      surfaceContainer: const Color(0xFFF1F1EC),
      surfaceContainerHigh: const Color(0xFFEAEAE4),
      surfaceContainerHighest: const Color(0xFFE3E3DC),
      onSurface: const Color(0xFF14181A),
      onSurfaceVariant: const Color(0xFF5A6468),
      outlineVariant: const Color(0xFFD8D8D0),
    );
    return _base(scheme, Brightness.light);
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    ).copyWith(
      primary: const Color(0xFF9BC7D4),
      onPrimary: const Color(0xFF06222B),
      surface: const Color(0xFF0D1113),
      surfaceContainerLowest: const Color(0xFF080B0C),
      surfaceContainerLow: const Color(0xFF141A1C),
      surfaceContainer: const Color(0xFF192023),
      surfaceContainerHigh: const Color(0xFF212A2D),
      surfaceContainerHighest: const Color(0xFF2B3539),
      onSurface: const Color(0xFFE8EBEB),
      onSurfaceVariant: const Color(0xFF9AA5A9),
      outlineVariant: const Color(0xFF2C3639),
    );
    return _base(scheme, Brightness.dark);
  }

  static ThemeData _base(ColorScheme scheme, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final textTheme = _textTheme(brightness);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      scaffoldBackgroundColor: scheme.surface,
      textTheme: textTheme,
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        systemOverlayStyle:
            isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.12),
        indicatorShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return textTheme.labelMedium?.copyWith(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.24 : 0.12),
        indicatorShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        selectedIconTheme: IconThemeData(color: scheme.primary, size: 22),
        unselectedIconTheme:
            IconThemeData(color: scheme.onSurfaceVariant, size: 22),
        selectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        unselectedLabelTextStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          textStyle: textTheme.labelLarge,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18),
          textStyle: textTheme.labelLarge,
          foregroundColor: scheme.onSurface,
          side: BorderSide(color: scheme.outlineVariant),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: textTheme.labelLarge,
          foregroundColor: scheme.primary,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.error, width: 1.2),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isDark ? scheme.surfaceContainerHighest : const Color(0xFF20282B),
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
        actionTextColor: isDark ? scheme.primary : const Color(0xFF9BD3E2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 2,
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle:
            textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surfaceContainerLow,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        dragHandleColor: scheme.outlineVariant,
        showDragHandle: true,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant.withValues(alpha: 0.75),
        thickness: 0.7,
        space: 0.7,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHigh,
        circularTrackColor: Colors.transparent,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.surfaceContainerHighest;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.outlineVariant;
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(textTheme.labelMedium),
          side:
              WidgetStatePropertyAll(BorderSide(color: scheme.outlineVariant)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: platform == TargetPlatform.windows ||
                    platform == TargetPlatform.linux ||
                    platform == TargetPlatform.macOS
                ? const FadeUpwardsPageTransitionsBuilder()
                : const CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }

  static TextTheme _textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;

    const fallback = <String>[
      'PingFang SC',
      'Noto Sans CJK SC',
      'Noto Sans SC',
      'Microsoft YaHei',
      'Heiti SC',
    ];

    final tuned = base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
          fontSize: 34,
          height: 1.18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8),
      headlineMedium: base.headlineMedium?.copyWith(
          fontSize: 26,
          height: 1.25,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4),
      headlineSmall: base.headlineSmall?.copyWith(
          fontSize: 22,
          height: 1.3,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3),
      titleLarge: base.titleLarge?.copyWith(
          fontSize: 19,
          height: 1.35,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2),
      titleMedium: base.titleMedium
          ?.copyWith(fontSize: 16, height: 1.4, fontWeight: FontWeight.w600),
      titleSmall: base.titleSmall?.copyWith(
          fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.1),
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 16, height: 1.6),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 14, height: 1.6),
      bodySmall: base.bodySmall?.copyWith(fontSize: 12.5, height: 1.55),
      labelLarge: base.labelLarge
          ?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600),
      labelMedium: base.labelMedium
          ?.copyWith(fontSize: 12.5, fontWeight: FontWeight.w500),
      labelSmall: base.labelSmall?.copyWith(
          fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 0.2),
    );

    return tuned.apply(fontFamilyFallback: fallback);
  }
}
