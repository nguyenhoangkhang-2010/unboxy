import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../library.dart';
import '../library_store.dart';
import '../ui/glass.dart';
import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'folder_view.dart';
import '../l10n.dart';
import 'image_screen.dart';

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

/// Kết quả đã nằm trong Documents thì nút này chỉ chép thêm một bản.
String exportLabel(String path) => Library.isShared(path)
    ? tr('Copy to another folder', 'Chép ra nơi khác')
    : tr('Save to device', 'Lưu ra máy');

Future<void> exportFolder(BuildContext context, Directory folder) async {
  String message;
  try {
    if (!await Library.exportFolder(folder)) return;
    message = tr(
      'Saved "${p.basename(folder.path)}".',
      'Đã lưu "${p.basename(folder.path)}".',
    );
  } on PlatformException {
    message = tr(
      'Could not save. Try another folder or check your free space.',
      'Không lưu được. Hãy thử thư mục khác hoặc kiểm tra dung lượng.',
    );
  }
  if (context.mounted) showMessage(context, message);
}

Future<void> openExternally(BuildContext context, String path) async {
  final result = await Library.openFile(path);
  if (!context.mounted || result == ResultType.done) return;
  showMessage(
    context,
    result == ResultType.noAppToOpen
        ? tr(
            'No app on this device can open this type of file.',
            'Máy chưa có app nào mở được loại file này.',
          )
        : tr('Could not open this file.', 'Không mở được file này.'),
  );
}

Future<void> shareFile(BuildContext anchor, String path) async {
  // iPad cần vị trí để neo bảng chia sẻ.
  final box = anchor.findRenderObject()! as RenderBox;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(path)],
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
    ),
  );
}

/// Tên mới hợp lệ, hoặc câu giải thích vì sao không dùng được.
String? nameProblem(String name, String oldPath) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return tr('Enter a name.', 'Hãy nhập tên.');
  if (trimmed.contains(RegExp(r'[/\\:*?"<>|\x00-\x1f]'))) {
    return tr(
      r'A name cannot contain / \ : * ? " < > |',
      r'Tên không được có các ký tự / \ : * ? " < > |',
    );
  }
  if (trimmed.startsWith('.')) {
    return tr(
      'A name cannot start with a dot.',
      'Tên không được bắt đầu bằng dấu chấm.',
    );
  }
  final target = p.join(p.dirname(oldPath), trimmed);
  if (target != oldPath &&
      FileSystemEntity.typeSync(target) != FileSystemEntityType.notFound) {
    return tr('This name is already used.', 'Đã có mục tên này.');
  }
  return null;
}

typedef ListedItem = ({FileSystemEntity entity, String detail, Color? accent});

enum _Action { export, share, rename, delete }

/// Sliver: thẻ chứa các file và thư mục, kèm mở, đổi tên, chia sẻ, lưu và xóa.
class ItemList extends StatefulWidget {
  const ItemList({
    super.key,
    required this.items,
    required this.onChanged,
    this.fresh = false,
    this.header,
    this.footer,
  });

  final List<ListedItem> items;

  /// Gọi khi nội dung trên đĩa có thể đã đổi.
  final Future<void> Function() onChanged;

  /// Vừa giải nén xong: các dòng lần lượt hiện ra.
  final bool fresh;
  final Widget? header;
  final Widget? footer;

  @override
  State<ItemList> createState() => _ItemListState();
}

class _ItemListState extends State<ItemList> {
  /// Mục đang thu lại trước khi biến khỏi danh sách.
  String? _leaving;

  Future<void> _open(FileSystemEntity item) async {
    if (item is Directory) {
      await openFolder(context, item);
      if (mounted) await widget.onChanged();
      return;
    }
    if (!ImageScreen.canShow(item.path)) {
      return openExternally(context, item.path);
    }
    final images = [
      for (final other in widget.items)
        if (ImageScreen.canShow(other.entity.path)) other.entity.path,
    ];
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            ImageScreen(paths: images, initial: images.indexOf(item.path)),
      ),
    );
  }

  Future<void> _showActions(FileSystemEntity item, BuildContext row) async {
    final isFolder = item is Directory;
    final action = await showGlassSheet<_Action>(context, (context) {
      Widget option(
        _Action action,
        IconData icon,
        String label, {
        Color? color,
      }) => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 26),
        minTileHeight: 54,
        leading: Icon(icon),
        title: Text(label, style: const TextStyle(fontSize: 17)),
        iconColor: color ?? glassForeground(context),
        textColor: color ?? glassForeground(context),
        onTap: () => Navigator.pop(context, action),
      );
      return Column(
        children: [
          ItemRow(path: item.path, isFolder: isFolder),
          if (isFolder && Library.canExport)
            option(
              _Action.export,
              CupertinoIcons.square_arrow_down,
              exportLabel(item.path),
            ),
          if (!isFolder)
            option(_Action.share, CupertinoIcons.share, tr('Share', 'Chia sẻ')),
          option(
            _Action.rename,
            CupertinoIcons.pencil,
            tr('Rename', 'Đổi tên'),
          ),
          option(
            _Action.delete,
            CupertinoIcons.trash,
            tr('Delete', 'Xóa'),
            color: Theme.of(context).colorScheme.error,
          ),
          const SizedBox(height: 10),
        ],
      );
    });
    if (action == null || !mounted) return;
    switch (action) {
      case _Action.export:
        await exportFolder(context, item as Directory);
      case _Action.share:
        if (row.mounted) await shareFile(row, item.path);
      case _Action.rename:
        await _rename(item);
      case _Action.delete:
        await _delete(item);
    }
  }

  Future<void> _rename(FileSystemEntity item) async {
    final name = await showGlassSheet<String>(
      context,
      (_) => _RenameSheet(path: item.path),
    );
    if (name == null || name == p.basename(item.path)) return;
    try {
      final target = p.join(p.dirname(item.path), name);
      await item.rename(target);
      if (mounted) {
        AppScope.maybeOf(context)?.archives.folderRenamed(item.path, target);
      }
    } on FileSystemException {
      if (mounted) {
        showMessage(context, tr('Could not rename.', 'Không đổi tên được.'));
      }
    }
    if (mounted) await widget.onChanged();
  }

  Future<void> _delete(FileSystemEntity item) async {
    final confirmed = await confirmDelete(
      context,
      title: tr(
        'Delete "${p.basename(item.path)}"?',
        'Xóa "${p.basename(item.path)}"?',
      ),
      message: tr(
        'The original archive is not affected.',
        'File nén gốc không bị ảnh hưởng.',
      ),
      action: tr('Delete', 'Xóa'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _leaving = item.path);
    final collapse = Future<void>.delayed(motion(context, 260));
    try {
      await item.delete(recursive: true);
    } on FileSystemException {
      if (mounted) {
        showMessage(context, tr('Could not delete.', 'Không xóa được.'));
      }
    }
    await collapse;
    if (!mounted) return;
    await widget.onChanged();
    if (mounted) setState(() => _leaving = null);
  }

  @override
  Widget build(BuildContext context) => SliverMainAxisGroup(
    slivers: [
      if (widget.header case final header?) SliverToBoxAdapter(child: header),
      SliverPadding(
        padding: groupMargin,
        sliver: DecoratedSliver(
          decoration: groupDecoration(context),
          sliver: SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            sliver: SliverList.separated(
              itemCount: widget.items.length,
              separatorBuilder: (_, _) => const RowDivider(),
              itemBuilder: (_, index) {
                final item = widget.items[index];
                final row = _row(item);
                return KeyedSubtree(
                  key: ValueKey(item.entity.path),
                  child: widget.fresh && index < 12
                      ? DropIn(index: index, child: row)
                      : row,
                );
              },
            ),
          ),
        ),
      ),
      if (widget.footer case final footer?) SliverToBoxAdapter(child: footer),
    ],
  );

  Widget _row(ListedItem item) => AnimatedSize(
    duration: motion(context, 240),
    curve: Curves.easeInOutCubic,
    alignment: Alignment.topCenter,
    child: item.entity.path == _leaving
        ? const SizedBox(width: double.infinity)
        : Builder(
            builder: (row) => ItemRow(
              path: item.entity.path,
              isFolder: item.entity is Directory,
              thumbnail: ImageScreen.canShow(item.entity.path),
              detail: item.detail,
              accent: item.accent,
              onTap: () => _open(item.entity),
              onMore: () => _showActions(item.entity, row),
            ),
          ),
  );
}

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showCupertinoDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Keep', 'Giữ lại')),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.path});

  final String path;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final String _old = p.basename(widget.path);
  late final _controller = TextEditingController(text: _old)
    // Chọn sẵn phần tên, chừa lại đuôi file.
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: FileSystemEntity.isDirectorySync(widget.path)
          ? _old.length
          : p.basenameWithoutExtension(_old).length,
    );
  String? _problem;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = nameProblem(_controller.text, widget.path);
    if (problem == null) {
      Navigator.pop(context, _controller.text.trim());
    } else {
      setState(() => _problem = problem);
    }
  }

  @override
  Widget build(BuildContext context) => InputSheet(
    title: tr('Rename', 'Đổi tên'),
    button: BigButton(label: tr('Rename', 'Đổi tên'), onPressed: _submit),
    child: TextField(
      controller: _controller,
      autofocus: true,
      onChanged: (_) => setState(() => _problem = null),
      onSubmitted: (_) => _submit(),
      decoration: sheetField(
        context,
        label: tr('New name', 'Tên mới'),
        error: _problem,
      ),
    ),
  );
}
