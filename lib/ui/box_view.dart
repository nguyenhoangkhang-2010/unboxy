import 'dart:math';

import 'package:flutter/material.dart';

import 'theme.dart';

enum BoxMood {
  /// Đóng nắp, đứng yên.
  closed,

  /// Đang đọc file: hộp lắc nhẹ.
  busy,

  /// Đang giải nén: mở nắp, giấy bay ra.
  unpacking,

  /// Xong: nắp mở, dấu tích hiện lên.
  done,
}

/// Chiếc hộp trong icon của app, cử động theo việc đang diễn ra.
class BoxView extends StatefulWidget {
  const BoxView({super.key, required this.mood});

  final BoxMood mood;

  @override
  State<BoxView> createState() => _BoxViewState();
}

class _BoxViewState extends State<BoxView> with TickerProviderStateMixin {
  late final _lid = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: _lidOpen ? 1 : 0,
  );
  late final _check = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
    value: widget.mood == BoxMood.done ? 1 : 0,
  );
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  bool get _lidOpen =>
      widget.mood == BoxMood.unpacking || widget.mood == BoxMood.done;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(BoxView old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _sync();
  }

  void _sync() {
    final still = MediaQuery.disableAnimationsOf(context);
    final done = widget.mood == BoxMood.done;
    if (still) {
      _lid.value = _lidOpen ? 1 : 0;
      _check.value = done ? 1 : 0;
    } else {
      _lidOpen ? _lid.forward() : _lid.reverse();
      done ? _check.forward() : _check.value = 0;
    }
    final moving =
        widget.mood == BoxMood.busy || widget.mood == BoxMood.unpacking;
    if (moving && !still) {
      if (!_loop.isAnimating) _loop.repeat();
    } else {
      _loop
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _lid.dispose();
    _check.dispose();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: Listenable.merge([_lid, _check, _loop]),
      builder: (context, _) => CustomPaint(
        size: Size.infinite,
        painter: _BoxPainter(
          lid: Curves.easeOutBack.transform(_lid.value),
          check: Curves.elasticOut.transform(_check.value),
          time: _loop.value,
          shaking: widget.mood == BoxMood.busy,
          sheets: widget.mood == BoxMood.unpacking,
        ),
      ),
    ),
  );
}

/// Vẽ trong khung 108x108 của icon, chỉ lấy phần giữa rộng 68.
class _BoxPainter extends CustomPainter {
  const _BoxPainter({
    required this.lid,
    required this.check,
    required this.time,
    required this.shaking,
    required this.sheets,
  });

  final double lid;
  final double check;
  final double time;
  final bool shaking;
  final bool sheets;

  static const _sheetCount = 5;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 68;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-54, -54);

    if (shaking) {
      // Lắc trong nửa đầu mỗi vòng rồi nghỉ, như đang nghe thử bên trong.
      final strength = time < 0.5 ? sin(time * 2 * pi) : 0.0;
      canvas
        ..translate(54, 80)
        ..rotate(sin(time * 16 * pi) * 0.07 * strength)
        ..translate(-54, -80 - 2.0 * strength);
    }

    _flap(canvas, left: true);
    _flap(canvas, left: false);
    if (sheets) _paintSheets(canvas);

    canvas.drawRRect(
      RRect.fromLTRBAndCorners(
        35,
        57,
        73,
        80,
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      ),
      Paint()..color = Palette.paper,
    );
    _tape(canvas);
    if (check > 0) _paintCheck(canvas);
    canvas.restore();
  }

  void _flap(Canvas canvas, {required bool left}) {
    Offset point(double closedX, double closedY, double openX, double openY) {
      final x = closedX + (openX - closedX) * lid;
      final y = closedY + (openY - closedY) * lid;
      return Offset(left ? x : 108 - x, y);
    }

    canvas.drawPath(
      Path()..addPolygon([
        point(35, 57.2, 35, 57.2),
        point(37, 49, 27, 46),
        point(54, 49, 45, 46),
        point(54, 57.2, 54, 57.2),
      ], true),
      Paint()..color = Palette.mint,
    );
  }

  /// Băng dính trên nắp, biến mất khi hộp mở.
  void _tape(Canvas canvas) {
    final opacity = (1 - lid * 3).clamp(0.0, 1.0);
    if (opacity == 0) return;
    canvas.drawRect(
      const Rect.fromLTRB(50.5, 49, 57.5, 65),
      Paint()..color = Palette.amber.withValues(alpha: opacity),
    );
  }

  void _paintSheets(Canvas canvas) {
    const colors = [
      Colors.white,
      Palette.amber,
      Colors.white,
      Palette.mint,
      Colors.white,
    ];
    for (var i = 0; i < _sheetCount; i++) {
      final t = (time + i / _sheetCount) % 1;
      final side = i.isEven ? 1 : -1;
      final rise = Curves.easeOut.transform(t);
      final opacity = lid.clamp(0.0, 1.0) * (t > 0.7 ? (1 - t) / 0.3 : 1);
      canvas
        ..save()
        ..translate(54 + side * (4 + 5.0 * (i % 3)) * rise, 68 - 48 * rise)
        ..rotate(side * 0.5 * rise);
      final paint = Paint()..color = colors[i].withValues(alpha: opacity);
      canvas
        ..drawPath(
          Path()..addPolygon(const [
            Offset(-5.5, -7),
            Offset(2, -7),
            Offset(5.5, -3.5),
            Offset(5.5, 7),
            Offset(-5.5, 7),
          ], true),
          paint,
        )
        ..restore();
    }
  }

  void _paintCheck(Canvas canvas) {
    canvas
      ..save()
      ..translate(54, 38)
      ..scale(check);
    canvas
      ..drawCircle(Offset.zero, 12, Paint()..color = Palette.amber)
      ..drawPath(
        Path()
          ..moveTo(-5, 0.5)
          ..lineTo(-1.4, 4.2)
          ..lineTo(5.4, -3.6),
        Paint()
          ..color = Palette.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_BoxPainter old) =>
      old.lid != lid ||
      old.check != check ||
      old.time != time ||
      old.shaking != shaking ||
      old.sheets != sheets;
}
