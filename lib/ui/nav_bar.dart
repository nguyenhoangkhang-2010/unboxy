import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'theme.dart';

/// Hình vẽ của từng trang trên thanh điều hướng.
enum NavGlyph { box, folder, gear }

/// Thanh điều hướng bằng kính, nổi trên nội dung. Giọt sáng chạy theo trang
/// đang chọn, giãn ra khi chạy nhanh; kéo ngang được để chuyển trang.
class NavBar extends StatefulWidget {
  const NavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelected,
  });

  final List<(NavGlyph, String)> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  State<NavBar> createState() => _NavBarState();
}

class _NavBarState extends State<NavBar> with SingleTickerProviderStateMixin {
  /// Vị trí giọt sáng, tính theo số thứ tự trang.
  late final _drop = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  var _dragging = false;

  int get _last => widget.items.length - 1;

  @override
  void didUpdateWidget(NavBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !_dragging) _settle();
  }

  @override
  void dispose() {
    _drop.dispose();
    super.dispose();
  }

  void _settle() {
    final target = widget.index.toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _drop.value = target;
      return;
    }
    _drop.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 460),
          bounce: 0.28,
        ),
        _drop.value,
        target,
        _drop.velocity,
      ),
    );
  }

  void _select(int index) {
    if (index == widget.index) return;
    HapticFeedback.selectionClick();
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Palette.isDark(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Glass(
              radius: 37,
              blur: 7,
              tint: dark ? const Color(0x99101C1A) : const Color(0xA8F7FFFC),
              child: SizedBox(
                height: 74,
                child: LayoutBuilder(
                  builder: (context, box) => _bar(box.maxWidth, dark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bar(double width, bool dark) {
    const inset = 5.0;
    final cell = (width - inset * 2) / widget.items.length;
    return GestureDetector(
      onHorizontalDragStart: (_) {
        _dragging = true;
        _drop.stop();
      },
      onHorizontalDragUpdate: (details) {
        _drop.value = ((details.localPosition.dx - inset) / cell - 0.5).clamp(
          0.0,
          _last.toDouble(),
        );
        _select(_drop.value.round());
      },
      onHorizontalDragEnd: (_) {
        _dragging = false;
        _settle();
      },
      onHorizontalDragCancel: () {
        _dragging = false;
        _settle();
      },
      child: AnimatedBuilder(
        animation: _drop,
        builder: (context, child) {
          final speed = _drop.isAnimating ? _drop.velocity.abs() : 0.0;
          final stretch = (speed * 0.035).clamp(0.0, 0.22);
          return Stack(
            children: [
              Positioned(
                left: inset + cell * _drop.value - cell * stretch / 2,
                top: inset + 64 * stretch * 0.18,
                width: cell * (1 + stretch),
                height: 64 * (1 - stretch * 0.36),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: dark
                          ? const [Color(0x3DFFFFFF), Color(0x1FFFFFFF)]
                          : const [Color(0xB3FFFFFF), Color(0x66FFFFFF)],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: dark ? 0.22 : 0.8),
                      width: 0.8,
                    ),
                  ),
                ),
              ),
              child!,
            ],
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: inset),
          child: Row(
            children: [
              for (var i = 0; i <= _last; i++) Expanded(child: _item(i, dark)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int i, bool dark) {
    final (glyph, label) = widget.items[i];
    final selected = i == widget.index;
    final color = dark ? Colors.white : Palette.ink;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: ValueKey('tab-$i'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _select(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TweenAnimationBuilder(
              duration: motion(context, 460),
              curve: selected ? Curves.easeOutBack : Curves.easeOutCubic,
              tween: Tween<double>(end: selected ? 1 : 0),
              builder: (_, value, _) => CustomPaint(
                size: const Size(36, 36),
                painter: _GlyphPainter(glyph, value, dark),
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                height: 1.2,
                letterSpacing: 0,
                color: color.withValues(alpha: selected ? 1 : 0.72),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vẽ trong khung 36x36. [t] chạy từ 0 (không chọn) đến 1 (đang chọn), có thể
/// vượt 1 một chút để nảy.
class _GlyphPainter extends CustomPainter {
  const _GlyphPainter(this.glyph, this.t, this.dark);

  final NavGlyph glyph;
  final double t;
  final bool dark;

  double get _mix => t.clamp(0.0, 1.0);

  /// Mảnh chính và mảnh phụ khi không chọn. Màu đặc để chỗ chồng nhau không
  /// hiện vệt.
  Color get _restMain =>
      dark ? const Color(0xFFBCCFCB) : const Color(0xFF54736E);
  Color get _restSide =>
      dark ? const Color(0xFF7E9490) : const Color(0xFF8FA9A4);

  Paint _main(Color active) =>
      Paint()..color = Color.lerp(_restMain, active, _mix)!;
  Paint _side(Color active) =>
      Paint()..color = Color.lerp(_restSide, active, _mix)!;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 36);
    switch (glyph) {
      case NavGlyph.box:
        _box(canvas);
      case NavGlyph.folder:
        _folder(canvas);
      case NavGlyph.gear:
        _gear(canvas);
    }
  }

  void _box(Canvas canvas) {
    // Tờ giấy trồi lên giữa hai nắp.
    if (_mix > 0) {
      canvas.drawRRect(
        RRect.fromLTRBR(13, 18 - 13 * t, 23, 22, const Radius.circular(2)),
        Paint()..color = const Color(0xFFFFBE33).withValues(alpha: _mix),
      );
    }
    for (final left in [true, false]) {
      Offset at(double cx, double cy, double ox, double oy) {
        final x = cx + (ox - cx) * t;
        return Offset(left ? x : 36 - x, cy + (oy - cy) * t);
      }

      canvas.drawPath(
        Path()..addPolygon([
          at(7, 17.2, 7, 17.2),
          at(8, 11, 2.5, 10.5),
          at(17.6, 11, 11.5, 10.5),
          at(17.6, 17.2, 17.6, 17.2),
        ], true),
        _side(dark ? Palette.mint : const Color(0xFF45B8A3)),
      );
    }
    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        7,
        17,
        29,
        31,
        bottomLeft: const Radius.circular(3.5),
        bottomRight: const Radius.circular(3.5),
      ),
      _main(dark ? Palette.paper : Palette.teal),
    );
  }

  void _folder(Canvas canvas) {
    final back = _side(dark ? Palette.mint : Palette.teal);
    canvas
      ..drawRRect(RRect.fromLTRBR(4, 9, 17, 20, const Radius.circular(3)), back)
      ..drawRRect(
        RRect.fromLTRBR(4, 12, 32, 29, const Radius.circular(3)),
        back,
      );
    if (_mix > 0) {
      for (final (dx, angle, color) in [
        (13.5, -0.14, Colors.white),
        (22.5, 0.12, const Color(0xFFFFBE33)),
      ]) {
        canvas
          ..save()
          ..translate(dx, 22 - 9 * t)
          ..rotate(angle * t)
          ..drawRRect(
            RRect.fromLTRBR(-5, -7, 5, 9, const Radius.circular(1.8)),
            Paint()..color = color.withValues(alpha: _mix),
          )
          ..restore();
      }
    }
    canvas.drawRRect(
      RRect.fromLTRBR(4, 17, 32, 31, const Radius.circular(3.5)),
      _main(dark ? Palette.paper : const Color(0xFF45B8A3)),
    );
  }

  void _gear(Canvas canvas) {
    final paint = _main(dark ? Palette.paper : Palette.teal);
    canvas
      ..save()
      ..translate(18, 19)
      ..rotate(t * pi / 2);
    for (var i = 0; i < 8; i++) {
      canvas
        ..save()
        ..rotate(i * pi / 4)
        ..drawRRect(
          RRect.fromLTRBR(-2.6, -13, 2.6, -6, const Radius.circular(1.6)),
          paint,
        )
        ..restore();
    }
    canvas
      ..drawCircle(Offset.zero, 9.4, paint)
      ..drawCircle(
        Offset.zero,
        3.8 + 0.8 * t,
        Paint()
          ..color = Color.lerp(
            dark ? const Color(0xFF243532) : Colors.white,
            const Color(0xFFFFBE33),
            _mix,
          )!,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.t != t || old.dark != dark;
}
