import 'dart:io';
import 'dart:math';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../library.dart';
import '../library_store.dart';
import '../ui/file_kind.dart';
import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import 'home_screen.dart';
import 'item_list.dart';
import '../l10n.dart';
import 'settings_screen.dart';

IconData kindIcon(FileKind kind) => switch (kind) {
  FileKind.image => CupertinoIcons.photo,
  FileKind.video => CupertinoIcons.film,
  FileKind.audio => CupertinoIcons.music_note_2,
  FileKind.document => CupertinoIcons.doc_text,
  FileKind.other => CupertinoIcons.square_grid_2x2,
};

/// Dung lượng gọn trên đầu trang Cài đặt.
class StorageSummary extends StatelessWidget {
  const StorageSummary({super.key, required this.store});

  final LibraryStore store;

  @override
  Widget build(BuildContext context) {
    final count = store.entries?.length ?? 0;
    final usage = store.usage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          count == 0
              ? tr('The library is empty', 'Thư viện đang trống')
              : tr(
                  '${formatSize(store.totalSize)} in ${plural(count, 'item')}',
                  '${formatSize(store.totalSize)} trong $count mục',
                ),
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Container(
            height: 14,
            width: double.infinity,
            color: Colors.black.withValues(alpha: 0.2),
            child: _bar(context, usage),
          ),
        ),
        if (usage.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 18,
            runSpacing: 6,
            children: [
              for (final (kind, _) in usage)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Dot(kind.onTeal),
                    const SizedBox(width: 7),
                    Text(kind.label),
                  ],
                ),
            ],
          ),
        ],
      ],
    );
  }

  /// Thanh mọc dài ra khi dung lượng thay đổi.
  Widget _bar(BuildContext context, List<(FileKind, int)> usage) =>
      TweenAnimationBuilder(
        key: ValueKey(store.totalSize),
        duration: motion(context, 700),
        curve: Curves.easeOutCubic,
        tween: Tween<double>(begin: 0, end: usage.isEmpty ? 0 : 1),
        builder: (_, value, child) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value,
          child: child,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (kind, size) in usage)
              Expanded(
                // Nhóm rất nhỏ vẫn thấy được một vạch.
                flex: (size * 1000 ~/ store.totalSize).clamp(12, 1000),
                child: ColoredBox(color: kind.onTeal),
              ),
          ],
        ),
      );
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 11,
    height: 11,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Xem cái gì chiếm chỗ và dọn bớt.
class StorageScreen extends StatelessWidget {
  const StorageScreen({super.key});

  static const _topCount = 5;

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final entries = [...?store.entries]
          ..sort((a, b) => b.size.compareTo(a.size));
        final usage = store.usage;
        return PageScaffold(
          title: tr('Storage', 'Dung lượng'),
          header: _Ring(total: store.totalSize, usage: usage),
          slivers: [
            if (entries.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Text(
                    tr(
                      'Nothing to clean up yet. Everything you extract is counted here.',
                      'Chưa có gì để dọn. Những gì bạn giải nén sẽ được thống kê '
                          'ở đây.',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else ...[
              SliverList.list(
                children: [
                  GroupTitle(tr('By file type', 'Theo loại file')),
                  GroupCard(
                    children: [
                      for (final (kind, size) in usage)
                        _KindRow(kind, size, size / store.totalSize),
                    ],
                  ),
                ],
              ),
              ItemList(
                header: GroupTitle(tr('Largest items', 'Chiếm nhiều chỗ nhất')),
                items: [for (final e in entries.take(_topCount)) listEntry(e)],
                onChanged: store.reload,
              ),
              SliverList.list(
                children: [
                  const SizedBox(height: 22),
                  GroupCard(
                    children: [
                      SettingsRow(
                        icon: CupertinoIcons.trash,
                        color: const Color(0xFFC0392B),
                        label: tr('Delete all', 'Xóa tất cả'),
                        detail: tr(
                          plural(entries.length, 'extracted item'),
                          '${entries.length} mục đã giải nén',
                        ),
                        trailing: null,
                        onTap: () => _deleteAll(context, store, entries.length),
                      ),
                    ],
                  ),
                  _Footnote(
                    tr(
                      'Original archives and anything you saved to the device are not counted here and are not deleted.',
                      'File nén gốc và những gì bạn đã lưu ra máy không nằm '
                          'trong số này và không bị xóa.',
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _deleteAll(
    BuildContext context,
    LibraryStore store,
    int count,
  ) async {
    final confirmed = await confirmDelete(
      context,
      title: tr(
        count == 1 ? 'Delete 1 item?' : 'Delete all $count items?',
        'Xóa cả $count mục?',
      ),
      message: tr(
        'Everything extracted in the app will be gone for good. Original archives and anything you saved to the device are not affected.',
        'Mọi thứ đã giải nén trong app sẽ mất và không lấy lại được. '
            'File nén gốc và những gì bạn đã lưu ra máy không bị ảnh hưởng.',
      ),
      action: tr('Delete all', 'Xóa hết'),
    );
    if (!confirmed) return;
    try {
      await store.deleteAll();
      if (context.mounted) {
        showMessage(context, tr('Everything was deleted.', 'Đã xóa tất cả.'));
      }
    } on FileSystemException {
      if (context.mounted) {
        showMessage(
          context,
          tr('Some items could not be deleted.', 'Có mục không xóa được.'),
        );
      }
    }
  }
}

class _Footnote extends StatelessWidget {
  const _Footnote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 10, 32, 0),
    child: Text(
      text,
      style: TextStyle(fontSize: 13.5, color: Palette.secondaryText(context)),
    ),
  );
}

class _KindRow extends StatelessWidget {
  const _KindRow(this.kind, this.size, this.share);

  final FileKind kind;
  final int size;
  final double share;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Row(
      children: [
        IconTile(kindIcon(kind), kind.color),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      kind.label,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    formatSize(size),
                    style: TextStyle(color: Palette.secondaryText(context)),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              LinearProgressIndicator(
                value: share,
                minHeight: 6,
                borderRadius: BorderRadius.circular(3),
                color: kind.color,
                backgroundColor: kind.color.withValues(alpha: 0.16),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Vòng tròn chia phần theo loại file, tổng dung lượng ở giữa.
class _Ring extends StatelessWidget {
  const _Ring({required this.total, required this.usage});

  final int total;
  final List<(FileKind, int)> usage;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 184,
      child: TweenAnimationBuilder(
        duration: motion(context, 900),
        curve: Curves.easeOutCubic,
        tween: Tween<double>(begin: 0, end: 1),
        builder: (_, value, child) => CustomPaint(
          painter: _RingPainter([
            for (final (kind, size) in usage) (kind.onTeal, size / total),
          ], value),
          child: child,
        ),
        child: Padding(
          padding: const EdgeInsets.all(34),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              children: [
                Text(
                  formatSize(total),
                  style: const TextStyle(
                    fontSize: 30,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(tr('used', 'đã dùng'), style: TextStyle(fontSize: 15)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.parts, this.t);

  final List<(Color, double)> parts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 20.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.butt
      ..color = color;
    canvas.drawArc(rect, 0, 2 * pi, false, stroke(Colors.black26));
    final gap = parts.length > 1 ? 0.035 : 0.0;
    var start = -pi / 2;
    for (final (color, share) in parts) {
      final sweep = share * 2 * pi * t;
      canvas.drawArc(
        rect,
        start + gap / 2,
        max(sweep - gap, 0.02 * t),
        false,
        stroke(color),
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.parts != parts;
}
