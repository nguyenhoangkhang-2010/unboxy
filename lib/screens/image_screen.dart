import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/gestures.dart' show DeviceGestureSettings;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../ui/glass.dart';
import '../ui/widgets.dart';
import '../l10n.dart';
import 'item_list.dart';

/// Xem ảnh toàn màn hình, vuốt ngang để sang ảnh khác trong cùng thư mục.
class ImageScreen extends StatefulWidget {
  const ImageScreen({super.key, required this.paths, required this.initial});

  final List<String> paths;
  final int initial;

  static bool canShow(String path) => const {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
  }.contains(p.extension(path).toLowerCase());

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> {
  late final _pages = PageController(initialPage: widget.initial);
  late var _index = widget.initial;

  /// Đang phóng to thì kéo để xem các góc ảnh, không sang ảnh khác.
  var _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.paths[_index];
    return Theme(
      data: ThemeData.dark(),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: PageView.builder(
                controller: _pages,
                physics: _zoomed ? const NeverScrollableScrollPhysics() : null,
                itemCount: widget.paths.length,
                onPageChanged: (index) => setState(() => _index = index),
                itemBuilder: (_, index) => _ZoomableImage(
                  key: ValueKey(widget.paths[index]),
                  path: widget.paths[index],
                  onZoom: (zoomed) {
                    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                  },
                ),
              ),
            ),
            Positioned(
              top: MediaQuery.paddingOf(context).top + 6,
              left: 14,
              right: 14,
              child: _bar(path),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(String path) => Row(
    children: [
      const GlassBack(),
      const SizedBox(width: 10),
      Expanded(
        child: Center(
          child: Glass(
            radius: 23,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 5),
              child: Column(
                children: [
                  Text(
                    p.basename(path),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (widget.paths.length > 1)
                    Text(
                      tr(
                        'Photo ${_index + 1} of ${widget.paths.length}',
                        'Ảnh ${_index + 1} trong ${widget.paths.length}',
                      ),
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(fontSize: 12, color: Colors.white),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: 10),
      Builder(
        builder: (button) => GlassButton(
          icon: CupertinoIcons.share,
          tooltip: tr('Share', 'Chia sẻ'),
          onPressed: () => shareFile(button, path),
        ),
      ),
    ],
  );
}

class _ZoomableImage extends StatefulWidget {
  const _ZoomableImage({super.key, required this.path, required this.onZoom});

  final String path;
  final ValueChanged<bool> onZoom;

  @override
  State<_ZoomableImage> createState() => _ZoomableImageState();
}

class _ZoomableImageState extends State<_ZoomableImage> {
  final _transform = TransformationController();
  Offset _tap = Offset.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  var _zoomed = false;

  void _report() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    widget.onZoom(zoomed);
  }

  /// Chạm hai lần để phóng to chỗ vừa chạm, hoặc thu lại.
  void _toggle() {
    const scale = 2.5;
    _transform.value = _transform.value.getMaxScaleOnAxis() > 1.01
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(
              -_tap.dx * (scale - 1),
              -_tap.dy * (scale - 1),
              0,
              1,
            )
            ..scaleByDouble(scale, scale, scale, 1));
    _report();
  }

  @override
  Widget build(BuildContext context) {
    final view = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    return GestureDetector(
      onDoubleTapDown: (details) => _tap = details.localPosition,
      onDoubleTap: _toggle,
      // Chưa phóng to thì khung ảnh nhận kéo muộn hơn, nhường cho việc vuốt
      // sang ảnh khác. Chụm hai ngón vẫn phóng to như thường.
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          gestureSettings: _zoomed
              ? null
              : const DeviceGestureSettings(touchSlop: 120),
        ),
        child: InteractiveViewer(
          transformationController: _transform,
          maxScale: 6,
          onInteractionEnd: (_) => _report(),
          child: SizedBox.expand(
            child: Image(
              // Đủ nét khi phóng to 2 lần mà không nạp nguyên ảnh rất lớn.
              image: ResizeImage(
                FileImage(File(widget.path)),
                width: (view.width * ratio * 2).round(),
                height: (view.height * ratio * 2).round(),
                policy: ResizeImagePolicy.fit,
              ),
              errorBuilder: (context, _, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FileBadge(widget.path),
                      const SizedBox(height: 16),
                      Text(
                        tr(
                          'Could not show this photo.',
                          'Không hiện được ảnh này.',
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => openExternally(context, widget.path),
                        child: Text(
                          tr('Open with another app', 'Mở bằng app khác'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
