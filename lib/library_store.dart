import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'library.dart';
import 'settings.dart';
import 'l10n.dart';
import 'ui/file_kind.dart';

/// Một mục ở thư mục gốc của thư viện.
class LibraryEntry {
  const LibraryEntry({
    required this.path,
    required this.isFolder,
    required this.size,
    required this.fileCount,
    required this.changed,
    required this.kinds,
  });

  final String path;
  final bool isFolder;
  final int size;
  final int fileCount;
  final DateTime changed;

  /// Dung lượng theo từng nhóm file.
  final Map<FileKind, int> kinds;

  /// Nhóm chiếm nhiều chỗ nhất.
  FileKind get mainKind => kinds.entries
      .fold(
        const MapEntry(FileKind.other, -1),
        (best, next) => next.value > best.value ? next : best,
      )
      .key;

  String get name => p.basename(path);
  FileSystemEntity get entity => isFolder ? Directory(path) : File(path);
}

/// Danh sách đã giải nén, dùng chung cho Trang chủ, Thư viện và Cài đặt.
class LibraryStore extends ChangeNotifier {
  LibraryStore(this.library) {
    reload();
  }

  final Library library;

  /// Mới nhất đứng trước. Null khi chưa đọc xong lần đầu.
  List<LibraryEntry>? entries;
  var _run = 0;
  var _disposed = false;

  int get totalSize => entries?.fold<int>(0, (sum, e) => sum + e.size) ?? 0;

  /// Dung lượng cả thư viện theo nhóm, nhóm lớn đứng trước.
  List<(FileKind, int)> get usage {
    final totals = <FileKind, int>{};
    for (final entry in entries ?? const <LibraryEntry>[]) {
      entry.kinds.forEach(
        (kind, size) => totals[kind] = (totals[kind] ?? 0) + size,
      );
    }
    return [
      for (final MapEntry(key: kind, value: size) in totals.entries)
        if (size > 0) (kind, size),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
  }

  Future<void> reload() async {
    final run = ++_run;
    final root = library.root.path;
    final result = await Isolate.run(() => _scan(root));
    // Lần đọc sau đã bắt đầu thì bỏ kết quả cũ.
    if (_disposed || run != _run) return;
    entries = result;
    notifyListeners();
  }

  Future<void> deleteAll() async {
    try {
      for (final entry in entries ?? const <LibraryEntry>[]) {
        await entry.entity.delete(recursive: true);
      }
    } finally {
      await reload();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static List<LibraryEntry> _scan(String root) {
    final entries = <LibraryEntry>[];
    for (final item in Directory(root).listSync(followLinks: false)) {
      try {
        var size = 0;
        var count = 0;
        final kinds = <FileKind, int>{};
        final files = item is Directory
            ? item.listSync(recursive: true, followLinks: false)
            : [item];
        for (final file in files.whereType<File>()) {
          final length = file.lengthSync();
          final kind = FileKind.of(file.path);
          size += length;
          kinds[kind] = (kinds[kind] ?? 0) + length;
          count++;
        }
        entries.add(
          LibraryEntry(
            path: item.path,
            isFolder: item is Directory,
            size: size,
            fileCount: count,
            changed: item.statSync().changed,
            kinds: kinds,
          ),
        );
      } on FileSystemException {
        // Mục vừa bị xóa trong lúc đọc.
      }
    }
    return entries..sort((a, b) => b.changed.compareTo(a.changed));
  }
}

/// Dữ liệu cả app cần, mở một lần khi khởi động.
class AppData {
  AppData({required this.store, required this.settings});

  static Future<AppData> open() async {
    final library = await Library.open();
    final support = await getApplicationSupportDirectory();
    return AppData(
      store: LibraryStore(library),
      settings: Settings(File(p.join(support.path, 'settings.json'))),
    );
  }

  final LibraryStore store;
  final Settings settings;
}

/// Đưa [AppData] xuống mọi màn hình.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.data, required super.child});

  final AppData data;

  static AppData? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()?.data;

  static AppData of(BuildContext context) => maybeOf(context)!;

  @override
  bool updateShouldNotify(AppScope old) => data != old.data;
}

/// "hôm nay", "hôm qua" hoặc ngày tháng.
String formatDay(DateTime time, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(time.year, time.month, time.day)).inHours;
  if (days < 12) return tr('today', 'hôm nay');
  if (days < 36) return tr('yesterday', 'hôm qua');
  final sameYear = time.year == today.year;
  if (isVietnamese) {
    return '${time.day}/${time.month}${sameYear ? '' : '/${time.year}'}';
  }
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[time.month - 1]} ${time.day}'
      '${sameYear ? '' : ', ${time.year}'}';
}
