import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../library.dart';
import '../library_store.dart';
import '../ui/glass.dart';
import '../ui/page_scaffold.dart';
import '../ui/widgets.dart';
import '../l10n.dart';
import 'item_list.dart';

Future<void> openFolder(BuildContext context, Directory folder) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => FolderScreen(folder: folder)),
    );

/// Nội dung một thư mục đã giải nén.
class FolderScreen extends StatefulWidget {
  const FolderScreen({super.key, required this.folder, this.fresh = false});

  final Directory folder;

  /// Vừa giải nén xong: các dòng lần lượt hiện ra.
  final bool fresh;

  @override
  State<FolderScreen> createState() => _FolderScreenState();
}

class _FolderScreenState extends State<FolderScreen> {
  List<ListedItem>? _items;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    List<ListedItem>? items;
    try {
      items = [
        for (final entity in await listFolder(widget.folder))
          (
            entity: entity,
            detail: entity is File ? _sizeOf(entity) : '',
            accent: null,
          ),
      ];
    } on FileSystemException {
      // Hiện thông báo lỗi bên dưới.
    }
    if (!mounted) return;
    setState(() {
      _items = items;
      _failed = items == null;
    });
  }

  Future<void> _changed() async {
    // Dung lượng ở Trang chủ và Thư viện cũng đổi theo.
    AppScope.maybeOf(context)?.store.reload();
    await _load();
  }

  String _sizeOf(File file) {
    try {
      return formatSize(file.lengthSync());
    } on FileSystemException {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: p.basename(widget.folder.path),
    header: _items == null || _items!.isEmpty
        ? null
        : Text(
            tr(plural(_items!.length, 'item'), '${_items!.length} mục'),
            style: const TextStyle(fontSize: 16),
          ),
    slivers: [
      const SliverPadding(padding: EdgeInsets.only(top: 18)),
      switch (_items) {
        _ when _failed => _Note(
          tr('Could not read this folder.', 'Không đọc được thư mục này.'),
        ),
        null => const SliverToBoxAdapter(),
        [] => _Note(tr('This folder is empty.', 'Thư mục trống.')),
        final items => ItemList(
          items: items,
          fresh: widget.fresh,
          onChanged: _changed,
        ),
      },
    ],
    bottom: Library.canExport
        ? BottomAction(
            child: BigButton(
              label: tr('Save to device', 'Lưu ra máy'),
              icon: CupertinoIcons.square_arrow_down,
              onPressed: () => exportFolder(context, widget.folder),
            ),
          )
        : null,
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.all(40),
      child: Text(text, textAlign: TextAlign.center),
    ),
  );
}
