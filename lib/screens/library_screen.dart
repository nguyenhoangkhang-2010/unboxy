import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../library.dart';
import '../library_store.dart';
import '../settings.dart';
import '../ui/box_view.dart';
import '../ui/glass.dart';
import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import 'home_screen.dart';
import '../l10n.dart';
import 'item_list.dart';

/// Mọi thứ đã giải nén, tìm và sắp xếp được.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.onPickFile});

  final VoidCallback onPickFile;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  late final AppData _data = AppScope.of(context);
  final _search = TextEditingController();

  static Map<LibrarySort, String> get _sortNames => {
    LibrarySort.newest: tr('Newest', 'Mới nhất'),
    LibrarySort.name: tr('Name A to Z', 'Tên A đến Z'),
    LibrarySort.size: tr('Largest', 'Dung lượng lớn nhất'),
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<LibraryEntry> _visible(List<LibraryEntry> entries) {
    final query = plainText(_search.text.trim());
    final found = [
      for (final entry in entries)
        if (plainText(entry.name).contains(query)) entry,
    ];
    switch (_data.settings.sort) {
      case LibrarySort.newest:
        break; // Kho đã xếp sẵn mới nhất đứng trước.
      case LibrarySort.name:
        found.sort((a, b) => plainText(a.name).compareTo(plainText(b.name)));
      case LibrarySort.size:
        found.sort((a, b) => b.size.compareTo(a.size));
    }
    return found;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_data.store, _data.settings, _search]),
    builder: (context, _) {
      final entries = _data.store.entries;
      final hasItems = entries != null && entries.isNotEmpty;
      return PageScaffold(
        title: tr('Library', 'Thư viện'),
        showBack: false,
        action: hasItems ? _sortButton() : null,
        header: hasItems ? _searchBar() : null,
        slivers: switch (entries) {
          null => const [],
          [] => [
            SliverFillRemaining(hasScrollBody: false, child: _empty(context)),
          ],
          _ => [_list(context, _visible(entries))],
        },
      );
    },
  );

  Widget _sortButton() => Glass(
    radius: GlassButton.size / 2,
    child: Material(
      type: MaterialType.transparency,
      child: PopupMenuButton<LibrarySort>(
        tooltip: tr('Sort', 'Sắp xếp'),
        icon: Icon(
          CupertinoIcons.arrow_up_arrow_down,
          size: 20,
          color: glassForeground(context),
        ),
        initialValue: _data.settings.sort,
        onSelected: (sort) => _data.settings.sort = sort,
        itemBuilder: (_) => [
          for (final MapEntry(key: sort, value: name) in _sortNames.entries)
            PopupMenuItem(
              value: sort,
              child: Row(
                children: [
                  SizedBox(
                    width: 28,
                    child: sort == _data.settings.sort
                        ? const Icon(CupertinoIcons.checkmark, size: 17)
                        : null,
                  ),
                  Flexible(child: Text(name)),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _searchBar() => SearchBar(
    controller: _search,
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
      if (_search.text.isNotEmpty)
        IconButton(
          tooltip: tr('Clear search', 'Xóa chữ đã nhập'),
          onPressed: _search.clear,
          icon: const Icon(
            CupertinoIcons.clear_circled_solid,
            color: Colors.white,
            size: 20,
          ),
        ),
    ],
  );

  Widget _list(BuildContext context, List<LibraryEntry> entries) {
    if (entries.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            tr(
              'Nothing here is named "${_search.text.trim()}".',
              'Không có mục nào tên "${_search.text.trim()}".',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final size = entries.fold<int>(0, (sum, entry) => sum + entry.size);
    return ItemList(
      items: [for (final entry in entries) listEntry(entry)],
      onChanged: _data.store.reload,
      header: GroupTitle(
        tr(
          '${plural(entries.length, 'item')}, ${formatSize(size)}',
          '${entries.length} mục, ${formatSize(size)}',
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Container(
            width: 168,
            height: 168,
            decoration: BoxDecoration(
              color: Palette.stage(context),
              shape: BoxShape.circle,
            ),
            child: const BoxView(mood: BoxMood.closed),
          ),
          const SizedBox(height: 24),
          Text(
            tr('Nothing here yet', 'Chưa có gì ở đây'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              'Everything you extract appears on this page.',
              'Những gì bạn giải nén sẽ nằm ở trang này.',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: widget.onPickFile,
            child: Text(
              tr('Go to Home to choose a file', 'Về Trang chủ để chọn file'),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Chữ thường không dấu, để gõ "da lat" vẫn tìm ra "Đà Lạt".
String plainText(String text) {
  const groups = {
    'a': 'àáảãạăằắẳẵặâầấẩẫậ',
    'e': 'èéẻẽẹêềếểễệ',
    'i': 'ìíỉĩị',
    'o': 'òóỏõọôồốổỗộơờớởỡợ',
    'u': 'ùúủũụưừứửữự',
    'y': 'ỳýỷỹỵ',
    'd': 'đ',
  };
  final result = StringBuffer();
  for (final rune in text.toLowerCase().runes) {
    // Dấu rời, gặp trong tên file tạo trên máy Mac.
    if (rune >= 0x300 && rune <= 0x36f) continue;
    final letter = String.fromCharCode(rune);
    result.write(
      groups.entries
              .where((group) => group.value.contains(letter))
              .firstOrNull
              ?.key ??
          letter,
    );
  }
  return result.toString();
}
