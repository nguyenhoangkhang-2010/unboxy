import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Màu lấy từ icon: chiếc hộp trên nền xanh ngọc, mũi tên vàng.
abstract final class Palette {
  static const teal = Color(0xFF0F766E);
  static const tealDark = Color(0xFF0A4B46);
  static const mint = Color(0xFF9ADBCB);
  static const paper = Color(0xFFF2FFFB);
  static const amber = Color(0xFFFFD166);
  static const ink = Color(0xFF10302C);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  /// Nền của sân khấu (vùng có chiếc hộp).
  static Color stage(BuildContext context) => isDark(context) ? tealDark : teal;

  /// Nền trang và nền thẻ nằm trên nó.
  static Color page(BuildContext context) =>
      isDark(context) ? const Color(0xFF080E0D) : const Color(0xFFEDF4F2);
  static Color card(BuildContext context) =>
      isDark(context) ? const Color(0xFF16211F) : Colors.white;

  static Color secondaryText(BuildContext context) =>
      Theme.of(context).colorScheme.onSurfaceVariant;
}

/// Bo góc liền mạch như của Apple, không gãy ở chỗ nối với cạnh thẳng.
ShapeBorder smoothShape(double radius, {BorderSide side = BorderSide.none}) =>
    RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: side,
    );

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme.fromSeed(
    seedColor: Palette.teal,
    brightness: brightness,
  );
  final base = ThemeData(colorScheme: colors);
  // Chữ khít hơn mặc định của Android một chút.
  const tight = TextStyle(letterSpacing: 0);
  final text = base.textTheme.merge(
    const TextTheme(
      headlineLarge: tight,
      headlineMedium: tight,
      titleLarge: tight,
      titleMedium: tight,
      titleSmall: tight,
      bodyLarge: tight,
      bodyMedium: tight,
      bodySmall: tight,
      labelLarge: tight,
      labelMedium: tight,
    ),
  );
  final page = dark ? const Color(0xFF080E0D) : const Color(0xFFEDF4F2);
  return base.copyWith(
    scaffoldBackgroundColor: page,
    splashFactory: NoSplash.splashFactory,
    highlightColor: colors.onSurface.withValues(alpha: 0.06),
    textTheme: text.copyWith(
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: page,
      titleTextStyle: text.titleLarge?.copyWith(
        color: colors.onSurface,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: dark ? const Color(0xFF1E2B29) : Colors.white,
      shape: smoothShape(22),
      elevation: 12,
      shadowColor: Colors.black45,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: StadiumBorder(),
    ),
    cupertinoOverrideTheme: NoDefaultCupertinoThemeData(
      primaryColor: colors.primary,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}

/// Kéo quá đầu trang thì nảy lại, trên cả Android.
class SoftScroll extends MaterialScrollBehavior {
  const SoftScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// Nền xanh có ánh sáng loang, để tấm kính phía trên có cái mà khúc xạ.
class StageBackground extends StatelessWidget {
  const StageBackground({super.key, this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _GlowPainter(Palette.isDark(context)), child: child);
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.dark);

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..clipRect(rect)
      ..drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [Color(0xFF0D5B54), Color(0xFF083A36)]
                : const [Color(0xFF138A80), Color(0xFF0C635C)],
          ).createShader(rect),
      );
    void glow(Offset at, double radius, Color color) => canvas.drawCircle(
      at,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: at, radius: radius)),
    );
    final w = size.width;
    final strength = dark ? 0.5 : 1.0;
    glow(
      Offset(w * 0.92, 0),
      w * 0.75,
      const Color(0xFF5FD0B8).withValues(alpha: 0.42 * strength),
    );
    glow(
      Offset(w * 0.05, size.height),
      w * 0.6,
      const Color(0xFF2C6FB0).withValues(alpha: 0.32 * strength),
    );
    glow(
      Offset(w * 0.7, size.height * 1.05),
      w * 0.42,
      Palette.amber.withValues(alpha: 0.16 * strength),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.dark != dark;
}

/// Thời lượng chuyển động; bằng 0 khi người dùng tắt hiệu ứng trong Cài đặt.
Duration motion(BuildContext context, int milliseconds) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: milliseconds);
