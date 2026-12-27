import 'dart:io';
import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../archive/archive_service.dart';
import '../archive/risk.dart';
import '../archive/volumes.dart';
import '../library.dart';
import '../ui/box_view.dart';
import '../ui/glass.dart';
import '../ui/page_scaffold.dart';
import '../ui/stage.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import '../l10n.dart';
import 'folder_view.dart';

/// Xem nội dung file nén rồi giải nén. Trả về thư mục kết quả khi xong.
class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({
    super.key,
    required this.library,
    required this.paths,
    this.onExtractedAll,
  });

  final Library library;
  final List<String> paths;

  /// Gọi khi đã lấy ra đủ mọi file, không file nào lỗi.
  final void Function(Directory folder)? onExtractedAll;

  @override
  State<ArchiveScreen> createState() => ArchiveScreenState();
}

class ArchiveScreenState extends State<ArchiveScreen> {
  static String get _saveError => tr(
    'Could not save the extracted files.',
    'Không lưu được kết quả giải nén.',
  );

  ArchiveListing? _listing;
  String? _error;
  String? _password;
  ExtractTask? _task;
  var _cancelling = false;

  /// Các file có thể chạy hoặc cài chương trình.
  var _risky = const <String>[];

  /// Số byte của lần giải nén đang chạy.
  var _total = 0;
  ExtractReport? _done;

  /// [ArchiveItem.index] của các file đã tích. Rỗng nghĩa là lấy tất cả.
  final _selected = <int>{};

  /// File xếp theo thư mục chứa nó, giữ thứ tự trong file nén.
  late List<(String, List<ArchiveItem>)> _groups;
  final _progress = ValueNotifier(const ExtractProgress(0, ''));

  bool get isExtracting => _task != null;

  String get _title => archiveTitle(widget.paths.first);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _task?.cancel();
    _progress.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    while (true) {
      try {
        final listing = await listArchive(
          widget.paths,
          workDir: widget.library.workDir,
          password: _password,
        );
        if (!mounted) return;
        setState(() {
          _listing = listing;
          _risky = riskyFiles(listing.files.map((file) => file.path));
          _groups = _groupByFolder(listing.files);
        });
        return;
      } on ArchiveFailure catch (failure) {
        if (!mounted) return;
        if (!_isPasswordProblem(failure)) {
          setState(() => _error = failure.message);
          return;
        }
        // Tên file cũng bị mã hóa: không có mật khẩu thì chưa xem được gì.
        if (!await _askPassword(wrong: _password != null)) {
          // Màn hình có thể đã bị đóng vì app khác vừa gửi file mới đến.
          if (mounted && ModalRoute.of(context)!.isActive) {
            Navigator.pop(context);
          }
          return;
        }
      } catch (_) {
        if (mounted) {
          setState(
            () => _error = tr(
              'Could not read the archive.',
              'Không đọc được file nén.',
            ),
          );
        }
        return;
      }
    }
  }

  static List<(String, List<ArchiveItem>)> _groupByFolder(
    List<ArchiveItem> files,
  ) {
    final groups = <String, List<ArchiveItem>>{'.': []};
    for (final file in files) {
      final folder = p.posix.dirname(file.path.replaceAll(r'\', '/'));
      (groups[folder] ??= []).add(file);
    }
    return [
      for (final MapEntry(key: folder, value: files) in groups.entries)
        if (files.isNotEmpty) (folder, files),
    ];
  }

  /// Các file sẽ lấy ra.
  List<ArchiveItem> get _wanted => _selected.isEmpty
      ? _listing!.files
      : [
          for (final file in _listing!.files)
            if (_selected.contains(file.index)) file,
        ];

  int get _wantedSize => _wanted.fold(0, (sum, file) => sum + file.size);

  void _toggle(Iterable<ArchiveItem> files, {required bool select}) {
    HapticFeedback.selectionClick();
    setState(() {
      for (final file in files) {
        select ? _selected.add(file.index) : _selected.remove(file.index);
      }
    });
  }

  bool _isPasswordProblem(ArchiveFailure failure) =>
      failure.kind == FailureKind.needPassword ||
      failure.kind == FailureKind.wrongPassword;

  Future<bool> _askPassword({required bool wrong}) async {
    final password = await showGlassSheet<String>(
      context,
      (_) => _PasswordSheet(wrong: wrong),
    );
    if (password == null || !mounted) return false;
    _password = password;
    return true;
  }

  Future<void> _extract() async {
    setState(() => _error = null);
    if (_wanted.any((file) => file.isEncrypted) &&
        _password == null &&
        !await _askPassword(wrong: false)) {
      return;
    }
    if (!await _hasRoom() || !mounted) return;
    while (mounted) {
      try {
        final (report, folder) = await _runTask();
        if (_wanted.length == _listing!.files.length && report.failed.isEmpty) {
          widget.onExtractedAll?.call(folder);
        }
        if (!mounted) return;
        setState(() => _done = report);
        HapticFeedback.mediumImpact();
        // Chờ dấu tích hiện xong rồi mới sang thư mục kết quả.
        await Future<void>.delayed(const Duration(milliseconds: 1100));
        if (!mounted) return;
        if (report.failed.isNotEmpty || report.skippedLinks > 0) {
          await _showReport(report);
        }
        // Màn hình có thể đã bị đóng vì app khác vừa gửi file mới đến.
        if (!mounted || !ModalRoute.of(context)!.isCurrent) return;
        _task = null;
        Navigator.pushReplacement<void, Directory>(
          context,
          MaterialPageRoute(
            builder: (_) => FolderScreen(folder: folder, fresh: true),
          ),
          result: folder,
        );
        return;
      } on ArchiveFailure catch (failure) {
        if (!mounted) return;
        setState(() => _task = null);
        if (failure.kind == FailureKind.cancelled) return;
        if (!_isPasswordProblem(failure)) {
          setState(() => _error = failure.message);
          return;
        }
        if (!await _askPassword(wrong: _password != null)) return;
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _task = null;
          _error = _saveError;
        });
        return;
      }
    }
  }

  /// Hỏi trước khi máy có vẻ không đủ chỗ. Dung lượng ghi trong file nén có
  /// thể sai, nên người dùng vẫn được thử.
  Future<bool> _hasRoom() async {
    final free = await widget.library.device.freeSpace(
      widget.library.root.path,
    );
    if (free == null || !mounted) return true;
    // Với .tar.gz, máy phải bung lớp gzip ra trước.
    final layered =
        _listing!.files.length > 1 && isGzipName(widget.paths.first);
    final needed = _wantedSize + (layered ? _listing!.totalSize : 0);
    if (free >= needed) return true;
    return await showCupertinoDialog<bool>(
          context: context,
          builder: (context) => CupertinoAlertDialog(
            title: Text(tr('Low on space', 'Sắp hết chỗ trống')),
            content: Text(
              tr(
                'This needs ${formatSize(needed)}, but the device has ${formatSize(free)} free. Extraction will probably stop midway.',
                'Cần ${formatSize(needed)}, trong khi máy chỉ còn trống '
                    '${formatSize(free)}. Việc giải nén có thể dừng giữa chừng.',
              ),
            ),
            actions: [
              CupertinoDialogAction(
                isDefaultAction: true,
                onPressed: () => Navigator.pop(context, false),
                child: Text(tr('Cancel', 'Hủy')),
              ),
              CupertinoDialogAction(
                onPressed: () => Navigator.pop(context, true),
                child: Text(tr('Try anyway', 'Vẫn thử')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<(ExtractReport, Directory)> _runTask() async {
    final staging = widget.library.newStagingDir();
    final total = _total = _wantedSize;
    _progress.value = const ExtractProgress(0, '');
    final guard = BackgroundGuard(_title);
    try {
      final task = ExtractTask.start(
        widget.paths,
        stagingDir: staging,
        password: _password,
        only: _selected.isEmpty ? null : {..._selected},
        onProgress: (progress) {
          if (mounted) _progress.value = progress;
          if (total > 0) guard.update(progress.bytesDone / total);
        },
      );
      setState(() {
        _task = task;
        _cancelling = false;
      });
      final report = await task.result;
      final folder = await widget.library.commit(staging, _title);
      guard.succeeded(report);
      return (report, folder);
    } on ArchiveFailure catch (failure) {
      failure.kind == FailureKind.cancelled
          ? guard.cancelled()
          : guard.failed(failure.message);
      rethrow;
    } catch (_) {
      guard.failed(_saveError);
      rethrow;
    }
  }

  void _cancel() {
    _task?.cancel();
    setState(() => _cancelling = true);
  }

  Future<void> _showReport(ExtractReport report) => showCupertinoDialog<void>(
    context: context,
    builder: (context) => CupertinoAlertDialog(
      title: Text(
        tr(
          'Extracted ${plural(report.fileCount, 'file')}',
          'Đã giải nén ${report.fileCount} file',
        ),
      ),
      content: SingleChildScrollView(
        child: Text(
          [
            if (report.failed.isNotEmpty) ...[
              tr(
                '${plural(report.failed.length, 'file')} could not be extracted:',
                '${report.failed.length} file không giải nén được:',
              ),
              for (final item in report.failed.take(20))
                '${item.path}: ${_reason(item.kind)}',
              if (report.failed.length > 20)
                tr(
                  'and ${report.failed.length - 20} more',
                  'và ${report.failed.length - 20} file khác',
                ),
            ],
            if (report.skippedLinks > 0)
              tr(
                'Skipped ${plural(report.skippedLinks, 'symlink')}.',
                'Bỏ qua ${report.skippedLinks} liên kết (symlink).',
              ),
          ].join('\n'),
        ),
      ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('View result', 'Xem kết quả')),
        ),
      ],
    ),
  );

  String get _riskMessage {
    final name = p.posix.basename(_risky.first.replaceAll(r'\', '/'));
    final more = _risky.length - 1;
    return tr(
      '$name${more > 0 ? ' and ${plural(more, 'other file')}' : ''} can run or '
          'install software. Open it only if you trust the sender.',
      '$name${more > 0 ? ' và $more file khác' : ''} có thể chạy hoặc cài '
          'phần mềm. Chỉ mở khi bạn tin người gửi.',
    );
  }

  String _reason(FailureKind kind) => switch (kind) {
    FailureKind.unsupported => tr(
      'compression method not supported',
      'kiểu nén chưa hỗ trợ',
    ),
    FailureKind.tooLarge => tr('needs too much memory', 'cần quá nhiều bộ nhớ'),
    _ => tr('damaged data', 'dữ liệu bị hỏng'),
  };

  @override
  Widget build(BuildContext context) {
    final extracting = _task != null || _done != null;
    final listing = _listing;
    return PopScope(
      canPop: !extracting,
      child: StageScaffold(
        title: _title,
        showBack: !extracting,
        mood: switch (null) {
          _ when _done != null => BoxMood.done,
          _ when extracting => BoxMood.unpacking,
          _ when listing == null && _error == null => BoxMood.busy,
          _ => BoxMood.closed,
        },
        expanded: extracting,
        compactInfo: listing == null
            ? StageInfo(
                main: _error == null
                    ? tr('Reading…', 'Đang đọc…')
                    : tr('Could not open', 'Chưa mở được'),
              )
            : _selected.isEmpty
            ? StageInfo(
                main: tr(
                  plural(listing.files.length, 'file'),
                  '${listing.files.length} file',
                ),
                detail:
                    '${formatSize(listing.totalSize)}'
                    '${listing.isEncrypted ? tr(', password', ', có mật khẩu') : ''}',
              )
            : StageInfo(
                main: tr(
                  '${_selected.length} selected',
                  'Chọn ${_selected.length} file',
                ),
                detail:
                    '${formatSize(_wantedSize)}${tr(' of ', ' trong ')}'
                    '${formatSize(listing.totalSize)}',
              ),
        expandedInfo: _progressInfo(),
        body: Column(
          children: [
            AnimatedSize(
              duration: motion(context, 240),
              curve: Curves.easeOutCubic,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : _Note(_error!),
            ),
            if (_error == null && !extracting && _risky.isNotEmpty)
              _Note(_riskMessage, warning: true),
            Expanded(child: _contents()),
          ],
        ),
        button: listing == null
            ? null
            : AnimatedSwitcher(
                duration: motion(context, 260),
                child: _done != null
                    ? const SizedBox(height: 58, width: double.infinity)
                    : extracting
                    ? BigButton(
                        key: const ValueKey('cancel'),
                        label: _cancelling
                            ? tr('Cancelling…', 'Đang hủy…')
                            : tr('Cancel', 'Hủy'),
                        kind: ButtonKind.quiet,
                        onPressed: _cancelling ? null : _cancel,
                      )
                    : BigButton(
                        key: const ValueKey('extract'),
                        label: _selected.isNotEmpty
                            ? tr(
                                'Extract ${plural(_selected.length, 'file')}',
                                'Giải nén ${_selected.length} file',
                              )
                            : listing.files.length > 1
                            ? tr('Extract all', 'Giải nén tất cả')
                            : tr('Extract', 'Giải nén'),
                        icon: CupertinoIcons.tray_arrow_up,
                        onPressed: _extract,
                      ),
              ),
      ),
    );
  }

  Widget _contents() {
    final files = _listing?.files ?? const [];
    if (files.isEmpty) return const SizedBox.shrink();
    final bottom = MediaQuery.paddingOf(context).bottom + 20;
    // Chỉ có một file thì không cần chọn.
    if (files.length == 1) {
      return ListView(
        padding: EdgeInsets.fromLTRB(0, 18, 0, bottom),
        children: [
          GroupCard(
            children: [
              ItemRow(
                path: files.single.path,
                detail: formatSize(files.single.size),
              ),
            ],
          ),
        ],
      );
    }
    final allSelected = _selected.length == files.length;
    // Một danh sách phẳng để file nén hàng nghìn mục vẫn cuộn mượt.
    final rows = <Object>[
      for (final (folder, files) in _groups) ...[
        if (folder != '.') (folder, files),
        ...files,
      ],
    ];
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(32, 10, 20, 0),
          // Chữ to hoặc màn hình hẹp thì nút tự xuống dòng.
          sliver: SliverToBoxAdapter(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(tr('Tap files to select them', 'Chạm vào file để chọn')),
                TextButton(
                  onPressed: () => _toggle(files, select: !allSelected),
                  child: Text(
                    allSelected
                        ? tr('Clear', 'Bỏ chọn')
                        : tr('Select all', 'Chọn tất cả'),
                  ),
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: groupMargin.copyWith(bottom: bottom),
          sliver: DecoratedSliver(
            decoration: groupDecoration(context),
            sliver: SliverPadding(
              padding: const EdgeInsets.all(6),
              sliver: SliverList.separated(
                itemCount: rows.length,
                separatorBuilder: (_, _) => const RowDivider(),
                itemBuilder: (context, index) => Material(
                  type: MaterialType.transparency,
                  child: switch (rows[index]) {
                    final ArchiveItem file => ItemRow(
                      path: file.path,
                      detail: formatSize(file.size),
                      selected: _selected.contains(file.index),
                      onTap: () => _toggle([
                        file,
                      ], select: !_selected.contains(file.index)),
                    ),
                    (final String folder, final List<ArchiveItem> files) =>
                      _folderRow(folder, files),
                    _ => const SizedBox.shrink(),
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Dòng đầu của một thư mục: chạm để chọn cả thư mục.
  Widget _folderRow(String folder, List<ArchiveItem> files) {
    final count = files.where((f) => _selected.contains(f.index)).length;
    final value = switch (count) {
      0 => false,
      _ when count == files.length => true,
      _ => null,
    };
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      horizontalTitleGap: 14,
      leading: FileBadge(folder, isFolder: true),
      title: Text(
        folder.replaceAll('/', ' / '),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        tr(
          '${plural(files.length, 'file')} in folder',
          '${files.length} file trong thư mục',
        ),
      ),
      trailing: Tick(value),
      onTap: () => _toggle(files, select: value != true),
    );
  }

  Widget _progressInfo() {
    final text = Theme.of(context).textTheme;
    final big = text.displayLarge!.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w800,
      height: 1.1,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    if (_done case final done?) {
      return Column(
        children: [
          Text(tr('Done', 'Xong'), style: big),
          const SizedBox(height: 8),
          Text(
            tr(
              'Extracted ${plural(done.fileCount, 'file')}',
              'Đã lấy ra ${done.fileCount} file',
            ),
          ),
        ],
      );
    }
    return ValueListenableBuilder(
      valueListenable: _progress,
      builder: (context, progress, _) {
        final total = _total;
        // Chưa có byte nào (đang giải mã khối đầu): thanh chạy vô định.
        final started = progress.bytesDone > 0 && total > 0;
        final value = started
            ? (progress.bytesDone / total).clamp(0.0, 1.0)
            : 0.0;
        return Column(
          children: [
            Text('${(value * 100).floor()}%', style: big),
            const SizedBox(height: 16),
            TweenAnimationBuilder(
              duration: motion(context, 300),
              tween: Tween<double>(end: value),
              builder: (_, shown, _) => LinearProgressIndicator(
                value: started ? shown : null,
                minHeight: 12,
                borderRadius: BorderRadius.circular(6),
                color: Palette.amber,
                backgroundColor: Colors.black26,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              progress.currentPath.isEmpty
                  ? tr('Preparing…', 'Đang chuẩn bị…')
                  : p.basename(progress.currentPath),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text('${formatSize(progress.bytesDone)} / ${formatSize(total)}'),
          ],
        );
      },
    );
  }
}

/// Báo lỗi, hoặc nhắc cẩn thận khi [warning].
class _Note extends StatelessWidget {
  const _Note(this.message, {this.warning = false});

  final String message;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Palette.isDark(context);
    final foreground = warning
        ? (dark ? const Color(0xFFFFE2A3) : const Color(0xFF5A3E00))
        : colors.onErrorContainer;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: warning
            ? (dark ? const Color(0xFF4A3812) : const Color(0xFFFFEDC2))
            : colors.errorContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Icon(
            warning
                ? CupertinoIcons.exclamationmark_shield
                : CupertinoIcons.exclamationmark_circle,
            color: foreground,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(message, style: TextStyle(color: foreground)),
          ),
        ],
      ),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({required this.wrong});

  final bool wrong;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _controller = TextEditingController();
  var _hidden = true;

  @override
  void initState() {
    super.initState();
    if (widget.wrong) HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_controller.text.isNotEmpty) Navigator.pop(context, _controller.text);
  }

  @override
  Widget build(BuildContext context) => InputSheet(
    title: tr('Password required', 'File nén có mật khẩu'),
    button: ValueListenableBuilder(
      valueListenable: _controller,
      builder: (_, value, _) => BigButton(
        label: tr('Continue', 'Tiếp tục'),
        onPressed: value.text.isEmpty ? null : _submit,
      ),
    ),
    child: _Shake(
      enabled: widget.wrong,
      child: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: _hidden,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: (_) => _submit(),
        decoration: sheetField(
          context,
          label: tr('Password', 'Mật khẩu'),
          error: widget.wrong
              ? tr(
                  'Wrong password, try again.',
                  'Mật khẩu không đúng, hãy thử lại.',
                )
              : null,
          suffix: IconButton(
            tooltip: _hidden
                ? tr('Show password', 'Hiện mật khẩu')
                : tr('Hide password', 'Ẩn mật khẩu'),
            onPressed: () => setState(() => _hidden = !_hidden),
            icon: Icon(_hidden ? CupertinoIcons.eye : CupertinoIcons.eye_slash),
          ),
        ),
      ),
    ),
  );
}

/// Lắc ngang một lần khi mật khẩu sai.
class _Shake extends StatelessWidget {
  const _Shake({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    duration: enabled ? motion(context, 600) : Duration.zero,
    tween: Tween(begin: 0.0, end: 1.0),
    child: child,
    builder: (_, value, child) => Transform.translate(
      offset: Offset(enabled ? sin(value * 6 * pi) * 10 * (1 - value) : 0, 0),
      child: child,
    ),
  );
}
