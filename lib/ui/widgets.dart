import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import 'glass.dart';
import '../l10n.dart';
import 'theme.dart';

enum ButtonKind { primary, quiet }

/// Nút chính của màn hình, luôn nằm ở đáy. Lún xuống khi bấm.
class BigButton extends StatefulWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = ButtonKind.primary,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// [ButtonKind.quiet] là nút viền trắng, dùng trên nền xanh.
  final ButtonKind kind;

  @override
  State<BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<BigButton> {
  var _down = false;

  void _press() {
    HapticFeedback.lightImpact();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.kind == ButtonKind.primary;
    final foreground = primary ? Palette.ink : Colors.white;
    final enabled = widget.onPressed != null;
    final label = AnimatedSwitcher(
      duration: motion(context, 200),
      child: Row(
        key: ValueKey(widget.label),
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.icon case final icon?) ...[
            Icon(icon, size: 21),
            const SizedBox(width: 9),
          ],
          Flexible(child: Text(widget.label)),
        ],
      ),
    );
    final button = FilledButton(
      onPressed: enabled ? _press : null,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(58),
        shape: const StadiumBorder(),
        backgroundColor: Colors.transparent,
        foregroundColor: foreground,
        disabledBackgroundColor: Colors.transparent,
        disabledForegroundColor: foreground.withValues(alpha: 0.6),
        shadowColor: Colors.transparent,
        textStyle: Theme.of(context).textTheme.titleMedium!.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      child: label,
    );
    return Listener(
      onPointerDown: (_) => setState(() => _down = enabled),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: motion(context, 160),
        curve: Curves.easeOut,
        child: primary
            ? AnimatedOpacity(
                duration: motion(context, 200),
                opacity: enabled ? 1 : 0.62,
                child: DecoratedBox(decoration: _amberGlass, child: button),
              )
            : Glass(
                radius: 29,
                tint: const Color(0x33FFFFFF),
                shadow: false,
                child: button,
              ),
      ),
    );
  }

  /// Kính nhuộm vàng: sáng ở mép trên, đậm dần xuống dưới.
  static final _amberGlass = BoxDecoration(
    borderRadius: BorderRadius.circular(29),
    gradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFE096), Color(0xFFFFD166), Color(0xFFFFC445)],
      stops: [0, 0.45, 1],
    ),
    border: Border.all(color: const Color(0xB3FFF6DC)),
    boxShadow: const [
      BoxShadow(color: Color(0x33704A00), blurRadius: 18, offset: Offset(0, 7)),
    ],
  );
}

/// Tờ giấy gấp góc ghi đuôi file, tô màu theo loại; thư mục có hình thư mục.
class FileBadge extends StatelessWidget {
  const FileBadge(this.path, {super.key, this.isFolder = false, this.accent});

  final String path;
  final bool isFolder;

  /// Màu tờ giấy ló ra khỏi thư mục, cho biết bên trong chủ yếu là gì.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final extension = p.extension(path).replaceFirst('.', '').toUpperCase();
    return SizedBox(
      width: 40,
      height: 46,
      child: CustomPaint(
        painter: _BadgePainter(
          isFolder ? Palette.teal : _color(extension),
          isFolder,
          accent,
        ),
        child: isFolder || extension.isEmpty || extension.length > 4
            ? null
            : ExcludeSemantics(
                child: Align(
                  alignment: const Alignment(0, 0.45),
                  child: Text(
                    extension,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: extension.length > 3 ? 9.5 : 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  static Color _color(String extension) => switch (extension) {
    'JPG' ||
    'JPEG' ||
    'PNG' ||
    'GIF' ||
    'WEBP' ||
    'HEIC' ||
    'SVG' => const Color(0xFF2569B3),
    'MP4' || 'MKV' || 'MOV' || 'AVI' || 'WEBM' => const Color(0xFF7443B8),
    'MP3' || 'M4A' || 'FLAC' || 'WAV' || 'OGG' => const Color(0xFFB83E70),
    'PDF' || 'PPT' || 'PPTX' => const Color(0xFFB4500F),
    'XLS' || 'XLSX' || 'CSV' => const Color(0xFF24784A),
    'DOC' || 'DOCX' || 'TXT' || 'MD' => const Color(0xFF3A5FA8),
    'RAR' || 'CBR' => const Color(0xFF7443B8),
    'ZIP' || 'CBZ' => const Color(0xFF8A6100),
    '7Z' || 'CB7' => const Color(0xFF24784A),
    _ => const Color(0xFF5B6E6B),
  };
}

class _BadgePainter extends CustomPainter {
  const _BadgePainter(this.color, this.isFolder, this.accent);

  final Color color;
  final bool isFolder;
  final Color? accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (isFolder) {
      final back = Path()
        ..addRRect(RRect.fromLTRBR(1, 7, 19, 20, const Radius.circular(4)))
        ..addRRect(RRect.fromLTRBR(1, 11, 39, 38, const Radius.circular(4)));
      canvas.drawPath(back, Paint()..color = color);
      if (accent case final accent?) {
        canvas
          ..drawRRect(
            RRect.fromLTRBR(7, 9, 27, 30, const Radius.circular(2.5)),
            Paint()..color = Colors.white,
          )
          ..drawRRect(
            RRect.fromLTRBR(12, 12, 34, 30, const Radius.circular(2.5)),
            Paint()..color = accent,
          );
      }
      canvas.drawRRect(
        RRect.fromLTRBR(1, 19, 39, 41, const Radius.circular(4)),
        Paint()..color = Palette.mint,
      );
      return;
    }
    const fold = 11.0;
    final page = Path()
      ..moveTo(7, 1)
      ..lineTo(36 - fold, 1)
      ..lineTo(36, 1 + fold)
      ..lineTo(36, 41)
      ..arcToPoint(const Offset(32, 45), radius: const Radius.circular(4))
      ..lineTo(8, 45)
      ..arcToPoint(const Offset(4, 41), radius: const Radius.circular(4))
      ..lineTo(4, 5)
      ..arcToPoint(const Offset(8, 1), radius: const Radius.circular(4));
    canvas
      ..drawPath(page, Paint()..color = color)
      ..drawPath(
        Path()..addPolygon(const [
          Offset(36 - fold, 1),
          Offset(36, 1 + fold),
          Offset(36 - fold, 1 + fold),
        ], true),
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );
  }

  @override
  bool shouldRepaint(_BadgePainter old) =>
      old.color != color || old.isFolder != isFolder || old.accent != accent;
}

/// Một dòng file hoặc thư mục.
class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.path,
    this.detail = '',
    this.isFolder = false,
    this.thumbnail = false,
    this.onTap,
    this.onMore,
    this.selected,
    this.accent,
    this.trailing,
  });

  /// Hiện ở cuối dòng khi không có ô tích và nút tùy chọn.
  final Widget? trailing;

  /// Xem [FileBadge.accent].
  final Color? accent;

  final String path;
  final String detail;

  /// Có ô tích ở cuối dòng khi khác null.
  final bool? selected;
  final bool isFolder;

  /// Hiện ảnh thu nhỏ thay cho biểu tượng; [path] phải là file trên máy.
  final bool thumbnail;
  final VoidCallback? onTap;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.fromLTRB(16, 3, onMore == null ? 16 : 6, 3),
    horizontalTitleGap: 14,
    leading: thumbnail
        ? _thumbnail(context)
        : FileBadge(path, isFolder: isFolder, accent: accent),
    title: Text(
      p.posix.basename(path.replaceAll(r'\', '/')),
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
    ),
    subtitle: detail.isEmpty
        ? null
        : Text(detail, style: TextStyle(color: Palette.secondaryText(context))),
    onTap: onTap,
    onLongPress: onMore,
    shape: selected == null ? null : smoothShape(22),
    selected: selected ?? false,
    selectedTileColor: Theme.of(
      context,
    ).colorScheme.primaryContainer.withValues(alpha: 0.35),
    selectedColor: Theme.of(context).colorScheme.onSurface,
    trailing: selected != null
        ? Tick(selected)
        : onMore == null
        ? trailing
        : IconButton(
            tooltip: tr('Options', 'Tùy chọn'),
            onPressed: onMore,
            icon: Icon(
              CupertinoIcons.ellipsis,
              color: Palette.secondaryText(context),
            ),
          ),
  );

  Widget _thumbnail(BuildContext context) => SizedBox(
    width: 40,
    height: 46,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image(
        image: ResizeImage(
          FileImage(File(path)),
          width: (40 * MediaQuery.devicePixelRatioOf(context) * 2).round(),
        ),
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, _) =>
            frame == null ? FileBadge(path) : child,
        errorBuilder: (_, _, _) => FileBadge(path),
      ),
    ),
  );
}

/// Hiện dần từ trên xuống, dòng sau trễ hơn dòng trước: file vừa ra khỏi hộp.
class DropIn extends StatelessWidget {
  const DropIn({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = index * 45;
    final total = delay + 380;
    return TweenAnimationBuilder(
      duration: motion(context, total),
      tween: Tween(begin: 0.0, end: 1.0),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (_, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, -36 * (1 - value)),
          child: child,
        ),
      ),
    );
  }
}

/// Nội dung bảng kính có một ô nhập và một nút.
class InputSheet extends StatelessWidget {
  const InputSheet({
    super.key,
    required this.title,
    required this.child,
    required this.button,
  });

  final String title;
  final Widget child;
  final Widget button;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 2, 18, 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 16),
        child,
        const SizedBox(height: 16),
        button,
      ],
    ),
  );
}

/// Kiểu ô nhập dùng trong [InputSheet].
InputDecoration sheetField(
  BuildContext context, {
  required String label,
  String? error,
  Widget? suffix,
}) => InputDecoration(
  hintText: label,
  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
  errorText: error,
  errorMaxLines: 2,
  suffixIcon: suffix,
  filled: true,
  fillColor: Palette.isDark(context)
      ? const Color(0x1FFFFFFF)
      : const Color(0xB3FFFFFF),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide.none,
  ),
);

/// Ô tích tròn. [value] null nghĩa là mới chọn một phần.
class Tick extends StatelessWidget {
  const Tick(this.value, {super.key});

  final bool? value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      checked: value ?? false,
      mixed: value == null,
      child: AnimatedSwitcher(
        duration: motion(context, 180),
        switchInCurve: Curves.easeOutBack,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          switch (value) {
            true => CupertinoIcons.checkmark_circle_fill,
            false => CupertinoIcons.circle,
            null => CupertinoIcons.minus_circle_fill,
          },
          key: ValueKey(value),
          size: 26,
          color: value == false ? colors.outline : colors.primary,
        ),
      ),
    );
  }
}

/// Ô tìm kiếm trên nền xanh.
class StageSearchBar extends StatelessWidget {
  const StageSearchBar(this.controller, {super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (_, _) => SearchBar(
      controller: controller,
      hintText: tr('Search by name', 'Tìm theo tên'),
      elevation: const WidgetStatePropertyAll(0),
      constraints: const BoxConstraints(minHeight: 46),
      backgroundColor: const WidgetStatePropertyAll(Color(0x2EFFFFFF)),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(color: Colors.white, fontSize: 17),
      ),
      hintStyle: const WidgetStatePropertyAll(
        TextStyle(color: Color(0xD9FFFFFF), fontSize: 17),
      ),
      leading: const Padding(
        padding: EdgeInsets.only(left: 6),
        child: Icon(CupertinoIcons.search, color: Colors.white, size: 21),
      ),
      trailing: [
        if (controller.text.isNotEmpty)
          IconButton(
            tooltip: tr('Clear search', 'Xóa chữ đã nhập'),
            onPressed: controller.clear,
            icon: const Icon(
              CupertinoIcons.clear_circled_solid,
              color: Colors.white,
              size: 20,
            ),
          ),
      ],
    ),
  );
}
