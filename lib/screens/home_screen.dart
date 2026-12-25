import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../device_archives.dart';
import '../library.dart';
import '../library_store.dart';
import '../ui/box_view.dart';
import '../ui/page_scaffold.dart';
import '../ui/stage.dart';
import '../ui/widgets.dart';
import 'archive_screen.dart';
import 'device_archives_screen.dart';
import 'intro_screen.dart';
import '../l10n.dart';
import 'item_list.dart';

/// Dòng chú thích của một mục trong thư viện.
String entryDetail(LibraryEntry entry) =>
    '${entry.isFolder ? '${tr(plural(entry.fileCount, 'file'), '${entry.fileCount} file')}, ' : ''}'
    '${formatSize(entry.size)}, ${formatDay(entry.changed)}';

ListedItem listEntry(LibraryEntry entry) => (
  entity: entry.entity,
  detail: entryDetail(entry),
  accent: entry.mainKind.color,
);

/// Trang chủ: file nén có trong máy, các mục gần đây, và nút tự chọn file.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onShowLibrary});

  final VoidCallback onShowLibrary;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Số dòng của mỗi nhóm trước khi phải bấm "Xem tất cả".
  static const _shown = 5;

  late final AppData _data = AppScope.of(context);
  // Tạo mới mỗi lần mở: màn hình cũ có thể còn đang chạy hiệu ứng đóng.
  var _archiveKey = GlobalKey<ArchiveScreenState>();
  var _opening = false;
  var _incomingWaiting = false;

  @override
  void initState() {
    super.initState();
    Library.listenIncoming(_onIncoming);
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    // Mở app bằng một file nén thì vào thẳng file đó, giới thiệu để lần sau.
    final opened = await _openIncoming();
    if (opened || !mounted || _data.settings.introSeen) return;
    await showIntro(context);
    _data.settings.introSeen = true;
  }

  void _onIncoming() {
    if (!mounted) return;
    if (_archiveKey.currentState?.isExtracting ?? false) {
      _incomingWaiting = true;
      showMessage(
        context,
        tr(
          'The new file will open when extraction finishes.',
          'File mới sẽ được mở sau khi giải nén xong.',
        ),
      );
      return;
    }
    if (_opening) {
      _incomingWaiting = true;
      return;
    }
    Navigator.popUntil(context, (route) => route.isFirst);
    _openIncoming();
  }

  void _openWaiting() {
    if (mounted && _incomingWaiting) _openIncoming();
  }

  /// Mở file nén do app khác gửi đến, nếu có.
  Future<bool> _openIncoming() async {
    _incomingWaiting = false;
    final opened = await _takeAndShowIncoming();
    _openWaiting();
    return opened;
  }

  Future<bool> _takeAndShowIncoming() async {
    setState(() => _opening = true);
    final IncomingFiles? incoming;
    try {
      incoming = await Library.takeIncoming();
    } on PlatformException {
      if (mounted) {
        showMessage(
          context,
          tr(
            'Could not open the file. Check your free space and try again.',
            'Không mở được file. Hãy kiểm tra dung lượng trống rồi thử lại.',
          ),
        );
      }
      return true;
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    if (incoming == null) return false;
    if (mounted) await _showArchive(incoming.paths);
    if (await incoming.dir.exists()) {
      await incoming.dir.delete(recursive: true);
    }
    return true;
  }

  Future<void> _pick() async {
    await _pickAndShow();
    _openWaiting();
  }

  Future<void> _pickAndShow() async {
    setState(() => _opening = true);
    final List<PlatformFile> files;
    try {
      // Không lọc theo đuôi: Android không nhận ra .r00 và nhiều đuôi khác.
      files = await FilePicker.pickFiles();
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          tr('Could not open the chosen file.', 'Không mở được file đã chọn.'),
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _opening = false);
    }
    final paths = [for (final file in files) ?file.path];
    if (paths.isEmpty || !mounted) return;
    await _showArchive(paths);
    await Library.clearPickedCopies();
  }

  /// Mở thẳng file gốc, không cần bản chép tạm.
  Future<void> _openDevice(DeviceArchive archive) async {
    await _showArchive(
      archive.paths,
      onExtractedAll: (folder) => _data.archives.markExtracted(archive, folder),
    );
    unawaited(_data.archives.refresh());
    _openWaiting();
  }

  Future<void> _showArchive(
    List<String> paths, {
    void Function(Directory folder)? onExtractedAll,
  }) async {
    _archiveKey = GlobalKey();
    await Navigator.push<Directory>(
      context,
      MaterialPageRoute(
        builder: (_) => ArchiveScreen(
          key: _archiveKey,
          library: _data.store.library,
          paths: paths,
          onExtractedAll: onExtractedAll,
        ),
      ),
    );
    await _data.store.reload();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_data.store, _data.archives, _data.settings]),
    builder: (context, _) => _page(context, _data.store.entries),
  );

  Widget _page(BuildContext context, List<LibraryEntry>? entries) {
    final text = Theme.of(context).textTheme;
    final count = entries?.length;
    final archives = _data.archives;
    final found = archives.items ?? const <DeviceArchive>[];
    final asking =
        archives.hasAccess == false &&
        archives.supported &&
        !_data.settings.accessDeclined;
    // Chưa biết có quyền không, hoặc đang tìm lần đầu.
    final searching =
        archives.supported &&
        archives.hasAccess != false &&
        archives.items == null;
    return StageScaffold(
      title: appName,
      mood: _opening ? BoxMood.busy : BoxMood.closed,
      expanded: count == 0 && found.isEmpty && !asking && !searching,
      compactInfo: switch (count) {
        null => const SizedBox.shrink(),
        _ when archives.items != null => StageInfo(
          main: tr(plural(found.length, 'archive'), '${found.length} file nén'),
          detail: tr('on this device', 'trong máy'),
        ),
        0 => const StageInfo(main: 'RAR, ZIP, 7z', detail: 'TAR, GZ'),
        _ => StageInfo(
          main: tr(plural(count, 'item'), '$count mục'),
          detail: tr('extracted', 'đã giải nén'),
        ),
      },
      expandedInfo: Column(
        children: [
          Text(
            tr('Open your first archive', 'Mở file nén đầu tiên'),
            textAlign: TextAlign.center,
            style: text.headlineMedium!.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            tr(
              'RAR, ZIP, 7z, TAR and GZ.\n'
                  'For multi-part sets, select every part together.',
              'RAR, ZIP, 7z, TAR và GZ.\n'
                  'Bộ nhiều phần thì chọn tất cả cùng lúc.',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
      body: entries == null
          ? const SizedBox.shrink()
          : CustomScrollView(
              slivers: [
                if (asking)
                  SliverToBoxAdapter(
                    child: AccessCard(
                      onAllow: archives.requestAccess,
                      onLater: () => _data.settings.accessDeclined = true,
                    ),
                  ),
                if (searching && archives.hasAccess == true)
                  SliverToBoxAdapter(
                    child: GroupTitle(
                      tr('Looking for archives…', 'Đang tìm file nén…'),
                    ),
                  ),
                if (found.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: GroupTitle(tr('On this device', 'Trong máy')),
                  ),
                  DeviceArchiveList(
                    archives: archives,
                    items: found.take(_shown).toList(),
                    onOpen: _openDevice,
                  ),
                  if (found.length > _shown)
                    SliverToBoxAdapter(
                      child: _SeeAll(
                        tr(
                          'See all ${found.length} archives',
                          'Xem tất cả ${found.length} file nén',
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => DeviceArchivesScreen(
                              archives: archives,
                              onOpen: _openDevice,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
                if (entries.isNotEmpty)
                  ItemList(
                    items: [
                      for (final entry in entries.take(_shown))
                        listEntry(entry),
                    ],
                    onChanged: _data.store.reload,
                    header: GroupTitle(
                      found.isEmpty
                          ? tr('Recent', 'Gần đây')
                          : tr('Recently extracted', 'Vừa giải nén'),
                    ),
                    footer: entries.length <= _shown
                        ? null
                        : _SeeAll(
                            tr(
                              'See all ${entries.length} items',
                              'Xem tất cả ${entries.length} mục',
                            ),
                            onPressed: widget.onShowLibrary,
                          ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.paddingOf(context).bottom + 20,
                  ),
                ),
              ],
            ),
      onBoxTap: _opening ? null : _pick,
      button: BigButton(
        label: _opening
            ? tr('Opening…', 'Đang mở file…')
            : tr('Choose archive', 'Chọn file nén'),
        icon: _opening ? null : CupertinoIcons.add,
        onPressed: _opening ? null : _pick,
      ),
    );
  }
}

class _SeeAll extends StatelessWidget {
  const _SeeAll(this.label, {required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: TextButton(onPressed: onPressed, child: Text(label)),
    ),
  );
}
