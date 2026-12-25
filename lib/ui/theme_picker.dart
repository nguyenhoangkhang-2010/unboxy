import 'package:flutter/material.dart';

import 'theme.dart';
import '../l10n.dart';
import 'widgets.dart';

/// Chọn nền sáng/tối bằng hình thu nhỏ của chính app.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.value, required this.onChanged});

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (mode, label) in [
        (ThemeMode.system, tr('System', 'Theo máy')),
        (ThemeMode.light, tr('Light', 'Sáng')),
        (ThemeMode.dark, tr('Dark', 'Tối')),
      ]) ...[
        if (mode != ThemeMode.system) const SizedBox(width: 12),
        Expanded(child: _option(context, mode, label)),
      ],
    ],
  );

  Widget _option(BuildContext context, ThemeMode mode, String label) {
    final colors = Theme.of(context).colorScheme;
    final selected = mode == value;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => onChanged(mode),
        child: AnimatedContainer(
          duration: motion(context, 220),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: selected
                ? colors.primaryContainer.withValues(alpha: 0.6)
                : Colors.transparent,
            border: Border.all(
              width: 2,
              color: selected ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 0.92,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: CustomPaint(painter: _PreviewPainter(mode)),
                ),
              ),
              const SizedBox(height: 8),
              Tick(selected),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewPainter extends CustomPainter {
  const _PreviewPainter(this.mode);

  final ThemeMode mode;

  @override
  void paint(Canvas canvas, Size size) {
    if (mode != ThemeMode.dark) _screen(canvas, size, dark: false);
    if (mode == ThemeMode.dark) _screen(canvas, size, dark: true);
    if (mode == ThemeMode.system) {
      // Nửa sáng nửa tối, cắt chéo.
      canvas
        ..save()
        ..clipPath(
          Path()..addPolygon([
            Offset(size.width * 0.72, 0),
            Offset(size.width, 0),
            Offset(size.width, size.height),
            Offset(size.width * 0.28, size.height),
          ], true),
        );
      _screen(canvas, size, dark: true);
      canvas.restore();
    }
  }

  void _screen(Canvas canvas, Size size, {required bool dark}) {
    final w = size.width, h = size.height;
    RRect bar(double x, double y, double width, double height) =>
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * x, h * y, w * width, h * height),
          Radius.circular(h * height / 2),
        );
    final line = Paint()
      ..color = dark ? const Color(0xFF3C4B48) : const Color(0xFFC3D6D1);
    canvas
      ..drawRect(
        Offset.zero & size,
        Paint()
          ..color = dark ? const Color(0xFF0F1513) : const Color(0xFFF5FBF8),
      )
      ..drawRect(
        Rect.fromLTWH(0, 0, w, h * 0.34),
        Paint()..color = dark ? Palette.tealDark : Palette.teal,
      )
      ..drawRRect(bar(0.1, 0.13, 0.36, 0.08), Paint()..color = Colors.white)
      ..drawRRect(bar(0.1, 0.45, 0.62, 0.06), line)
      ..drawRRect(bar(0.1, 0.57, 0.46, 0.06), line)
      ..drawRRect(bar(0.1, 0.75, 0.8, 0.14), Paint()..color = Palette.amber);
  }

  @override
  bool shouldRepaint(_PreviewPainter old) => old.mode != mode;
}
