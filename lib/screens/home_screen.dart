import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../library.dart';
import '../library_store.dart';
import '../ui/box_view.dart';
import '../ui/page_scaffold.dart';
import '../ui/stage.dart';
import '../ui/widgets.dart';
import 'archive_screen.dart';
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

/// Trang chủ: chọn file nén và xem các mục gần đây.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onShowLibrary});

  final VoidCallback onShowLibrary;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _recentCount = 5;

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

  Future<void> _showArchive(List<String> paths) async {
    _archiveKey = GlobalKey();
    await Navigator.push<Directory>(
      context,
      MaterialPageRoute(
        builder: (_) => ArchiveScreen(
          key: _archiveKey,
          library: _data.store.library,
          paths: paths,
        ),
      ),
    );
    await _data.store.reload();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _data.store,
    builder: (context, _) => _page(context, _data.store.entries),
  );

  Widget _page(BuildContext context, List<LibraryEntry>? entries) {
    final text = Theme.of(context).textTheme;
    final count = entries?.length;
    return StageScaffold(
      title: appName,
      mood: _opening ? BoxMood.busy : BoxMood.closed,
      expanded: count == 0,
      compactInfo: count == null
          ? const SizedBox.shrink()
          : StageInfo(
              main: tr(plural(count, 'item'), '$count mục'),
              detail: tr('extracted', 'đã giải nén'),
            ),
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
      body: entries == null || entries.isEmpty
          ? const SizedBox.shrink()
          : CustomScrollView(
              slivers: [
                ItemList(
                  items: [
                    for (final entry in entries.take(_recentCount))
                      listEntry(entry),
                  ],
                  onChanged: _data.store.reload,
                  header: GroupTitle(tr('Recent', 'Gần đây')),
                  footer: entries.length <= _recentCount
                      ? null
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: TextButton(
                              onPressed: widget.onShowLibrary,
                              child: Text(
                                tr(
                                  'See all ${entries.length} items',
                                  'Xem tất cả ${entries.length} mục',
                                ),
                              ),
                            ),
                          ),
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
