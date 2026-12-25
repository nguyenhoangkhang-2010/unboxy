import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'theme.dart';

/// Shader kính lỏng, nạp một lần khi mở app. Null khi máy không chạy được.
abstract final class GlassShader {
  static ui.FragmentProgram? _program;

  static Future<void> load() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/glass.frag');
    } catch (_) {
      // Dùng kính mờ thường.
    }
  }
}

/// Có dùng hiệu ứng kính hay không, theo lựa chọn trong Cài đặt.
class GlassSettings extends InheritedWidget {
  const GlassSettings({super.key, required this.enabled, required super.child});

  final bool enabled;

  static bool enabledOf(BuildContext context) =>
      (context.dependOnInheritedWidgetOfExactType<GlassSettings>()?.enabled ??
          true) &&
      !MediaQuery.highContrastOf(context);

  @override
  bool updateShouldNotify(GlassSettings old) => enabled != old.enabled;
}

/// Tấm kính bo góc, bẻ hình và làm mờ nhẹ những gì nằm phía sau.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 32,
    this.tint,
    this.shadow = true,
    this.blur = 3,
  });

  final Widget child;
  final double radius;
  final Color? tint;
  final bool shadow;

  /// Độ mờ. Tăng lên khi trên kính có chữ cần đọc.
  final double blur;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final enabled = GlassSettings.enabledOf(context);
    final border = BorderRadius.circular(radius);
    final color =
        tint ?? (dark ? const Color(0x6B0E1B19) : const Color(0x73F7FFFC));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: border,
        boxShadow: shadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ]
            : null,
      ),
      child: enabled
          ? _GlassBackdrop(
              radius: radius,
              blur: blur,
              tint: color,
              shine: dark ? 0.42 : 0.6,
              pixelRatio: MediaQuery.devicePixelRatioOf(context),
              child: child,
            )
          : DecoratedBox(
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                  color.withValues(alpha: 0.6),
                  dark ? const Color(0xFF1B2826) : const Color(0xFFF3FAF8),
                ),
                borderRadius: border,
                border: Border.all(
                  color: dark ? Colors.white24 : Colors.black12,
                  width: 0.5,
                ),
              ),
              child: child,
            ),
    );
  }
}

class _GlassBackdrop extends SingleChildRenderObjectWidget {
  const _GlassBackdrop({
    required this.radius,
    required this.blur,
    required this.tint,
    required this.shine,
    required this.pixelRatio,
    required super.child,
  });

  final double radius;
  final double blur;
  final Color tint;
  final double shine;
  final double pixelRatio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderGlass(radius, blur, tint, shine, pixelRatio);

  @override
  void updateRenderObject(BuildContext context, _RenderGlass renderObject) =>
      renderObject
        ..radius = radius
        ..blur = blur
        ..tint = tint
        ..shine = shine
        ..pixelRatio = pixelRatio
        ..markNeedsPaint();
}

class _RenderGlass extends RenderProxyBox {
  _RenderGlass(this.radius, this.blur, this.tint, this.shine, this.pixelRatio);

  double radius;
  double blur;
  Color tint;
  double shine;
  double pixelRatio;

  final _shader = GlassShader._program?.fragmentShader();
  final _clip = LayerHandle<ClipRRectLayer>();
  Rect? _painted;
  var _watching = false;

  @override
  bool get alwaysNeedsCompositing => true;

  Rect get _global =>
      MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watching = true;
    _watch();
  }

  @override
  void detach() {
    _watching = false;
    super.detach();
  }

  /// Shader cần biết vị trí trên màn hình. Khi trang trượt, kính di chuyển mà
  /// không được vẽ lại, nên phải tự so vị trí sau mỗi khung hình.
  void _watch() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_watching) return;
      if (hasSize && _painted != null && _global != _painted) markNeedsPaint();
      _watch();
    });
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final bounds = Offset.zero & size;
    final rect = _painted = _global;
    var filter = ui.ImageFilter.blur(sigmaX: blur * 2, sigmaY: blur * 2);
    final shader = _shader;
    if (shader != null) {
      final scale = rect.width / size.width;
      final r = radius.clamp(0.0, size.shortestSide / 2) * scale;
      final values = [
        rect.left * pixelRatio,
        rect.top * pixelRatio,
        rect.width * pixelRatio,
        rect.height * pixelRatio,
        r * pixelRatio,
        (size.shortestSide * 0.36).clamp(8.0, 24.0) * scale * pixelRatio,
        (size.shortestSide * 0.5).clamp(12.0, 34.0) * scale * pixelRatio,
        tint.r,
        tint.g,
        tint.b,
        tint.a,
        shine,
      ];
      for (var i = 0; i < values.length; i++) {
        shader.setFloat(i + 2, values[i]);
      }
      filter = ui.ImageFilter.compose(
        outer: ui.ImageFilter.shader(shader),
        inner: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
      );
    }
    _clip.layer = context.pushClipRRect(
      true,
      offset,
      bounds,
      RRect.fromRectAndRadius(bounds, Radius.circular(radius)),
      (context, offset) => context.pushLayer(
        BackdropFilterLayer(filter: filter),
        (context, offset) {
          if (shader == null) {
            context.canvas.drawRect(offset & size, Paint()..color = tint);
          }
          super.paint(context, offset);
        },
        offset,
      ),
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _shader?.dispose();
    super.dispose();
  }
}

/// Nút tròn bằng kính trên đầu trang.
class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  static const size = 46.0;

  @override
  Widget build(BuildContext context) => Glass(
    radius: size / 2,
    child: SizedBox.square(
      dimension: size,
      child: Material(
        type: MaterialType.transparency,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          icon: Icon(icon, size: 22, color: glassForeground(context)),
        ),
      ),
    ),
  );
}

/// Nút lùi bằng kính.
class GlassBack extends StatelessWidget {
  const GlassBack({super.key});

  @override
  Widget build(BuildContext context) => GlassButton(
    icon: CupertinoIcons.chevron_back,
    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
    onPressed: () => Navigator.maybePop(context),
  );
}

/// Màu chữ và icon đọc rõ trên kính.
Color glassForeground(BuildContext context) =>
    Palette.isDark(context) ? Colors.white : Palette.ink;

/// Bảng kính trượt lên từ đáy, cách mép màn hình một khoảng như của iOS.
Future<T?> showGlassSheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Colors.black38,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          10,
          10,
          10,
          10 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          child: Glass(
            radius: 36,
            tint: Palette.isDark(context)
                ? const Color(0xC9121C1A)
                : const Color(0xD6F9FFFD),
            child: Material(
              type: MaterialType.transparency,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 5,
                      margin: const EdgeInsets.only(top: 10, bottom: 10),
                      decoration: BoxDecoration(
                        color: glassForeground(context).withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    builder(context),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

/// Nội dung nhạt dần khi chui dưới thanh kính, để chữ trên kính dễ đọc.
class EdgeFade extends StatelessWidget {
  const EdgeFade({
    super.key,
    required this.height,
    required this.color,
    required this.top,
  });

  final double height;
  final Color color;
  final bool top;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: top ? Alignment.topCenter : Alignment.bottomCenter,
          end: top ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            color.withValues(alpha: top ? 0.96 : 0.8),
            color.withValues(alpha: top ? 0.82 : 0.55),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.5, 1],
        ),
      ),
    ),
  );
}

/// Chỗ đặt nút chính, nổi phía trên thanh điều hướng hoặc mép dưới.
class BottomAction extends StatelessWidget {
  const BottomAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: child,
    ),
  );
}
