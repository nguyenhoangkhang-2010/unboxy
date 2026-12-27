import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../device_archives.dart';
import '../l10n.dart';
import '../library.dart';
import '../library_store.dart';
import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'library_screen.dart';

typedef OpenArchive = Future<void> Function(DeviceArchive archive);

/// Sliver: thẻ chứa các file nén có sẵn trong máy.
class DeviceArchiveList extends StatelessWidget {
  const DeviceArchiveList({
    super.key,
    required this.archives,
    required this.items,
    required this.onOpen,
  });

  final DeviceArchives archives;
  final List<DeviceArchive> items;
  final OpenArchive onOpen;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: groupMargin,
    sliver: DecoratedSliver(
      decoration: groupDecoration(context),
      sliver: SliverPadding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (_, _) => const RowDivider(),
          itemBuilder: (context, index) => _row(context, items[index]),
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, DeviceArchive archive) {
    final done = archives.extracted(archive) != null;
    final parts = archive.paths.length;
    return Material(
      type: MaterialType.transparency,
      child: ItemRow(
        path: archive.paths.first,
        detail: [
          if (done) tr('Extracted', 'Đã giải nén'),
          if (parts > 1) tr('$parts parts', '$parts phần'),
          formatSize(archive.size),
          formatDay(archive.modified),
          archive.folder,
        ].join(', '),
        trailing: done
            ? ExcludeSemantics(
                child: Icon(
                  CupertinoIcons.checkmark_circle_fill,
                  size: 22,
                  color: Theme.of(context).colorScheme.primary,
                ),
              )
            : const RowChevron(),
        onTap: () => onOpen(archive),
      ),
    );
  }
}

/// Mọi file nén trong máy, tìm theo tên hoặc thư mục.
class DeviceArchivesScreen extends StatefulWidget {
  const DeviceArchivesScreen({
    super.key,
    required this.archives,
    required this.onOpen,
  });

  final DeviceArchives archives;
  final OpenArchive onOpen;

  @override
  State<DeviceArchivesScreen> createState() => _DeviceArchivesScreenState();
}

class _DeviceArchivesScreenState extends State<DeviceArchivesScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.archives, _search]),
    builder: (context, _) {
      final query = plainText(_search.text.trim());
      final found = [
        for (final archive in widget.archives.items ?? const <DeviceArchive>[])
          if (plainText(archive.name).contains(query) ||
              plainText(archive.folder).contains(query))
            archive,
      ];
      final size = found.fold<int>(0, (sum, archive) => sum + archive.size);
      return PageScaffold(
        title: tr('On this device', 'Trong máy'),
        header: StageSearchBar(_search),
        slivers: found.isEmpty
            ? [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      query.isEmpty
                          ? tr(
                              'No archives found on this device.',
                              'Không có file nén nào trong máy.',
                            )
                          : tr(
                              'Nothing here is named "${_search.text.trim()}".',
                              'Không có mục nào tên "${_search.text.trim()}".',
                            ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ]
            : [
                SliverToBoxAdapter(
                  child: GroupTitle(
                    tr(
                      '${plural(found.length, 'archive')}, ${formatSize(size)}',
                      '${found.length} file nén, ${formatSize(size)}',
                    ),
                  ),
                ),
                DeviceArchiveList(
                  archives: widget.archives,
                  items: found,
                  onOpen: widget.onOpen,
                ),
              ],
      );
    },
  );
}

/// Giải thích vì sao cần quyền trước khi đưa sang trang của Android.
class AccessCard extends StatelessWidget {
  const AccessCard({super.key, required this.onAllow, required this.onLater});

  final VoidCallback onAllow;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: GroupCard(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    'Find the archives on this device',
                    'Tìm file nén có sẵn trong máy',
                  ),
                  style: text.titleLarge!.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Unboxy can list them here. Extracted files will be kept in Documents/Unboxy, so they stay if you remove the app.',
                    'Unboxy sẽ liệt kê chúng ngay tại đây. File giải nén ra được '
                        'lưu vào Documents/Unboxy, gỡ app cũng không mất.',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Android will ask you to allow access to all files. Nothing leaves your device.',
                    'Android sẽ hỏi quyền truy cập mọi file. Không có gì rời '
                        'khỏi máy của bạn.',
                  ),
                  style: TextStyle(color: Palette.secondaryText(context)),
                ),
                const SizedBox(height: 14),
                OverflowBar(
                  spacing: 8,
                  overflowSpacing: 4,
                  children: [
                    FilledButton(
                      onPressed: onAllow,
                      child: Text(tr('Allow access', 'Cho phép')),
                    ),
                    TextButton(
                      onPressed: onLater,
                      child: Text(tr('Not now', 'Để sau')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
