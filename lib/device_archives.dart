import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;

import 'archive/volumes.dart';
import 'device_storage.dart';
import 'library_store.dart';

/// Một file nén có sẵn trong máy, hoặc cả bộ RAR nhiều phần.
class DeviceArchive {
  const DeviceArchive({
    required this.paths,
    required this.size,
    required this.modified,
  });

  /// Xếp theo thứ tự phần, phần đầu đứng trước.
  final List<String> paths;
  final int size;
  final DateTime modified;

  String get name => p.basename(paths.first);
  String get folder => p.basename(p.dirname(paths.first));

  /// Tải lại một file khác trùng tên thì được coi là file mới.
  String get key =>
      '${paths.first}|$size|${modified.millisecondsSinceEpoch ~/ 1000}';
}

/// File nén tìm thấy trong máy, mới nhất đứng trước, và file nào đã giải nén.
///
/// Khi được phép xem bộ nhớ, thư viện cũng chuyển sang `Documents/Unboxy` để
/// gỡ app không mất file.
class DeviceArchives extends ChangeNotifier {
  DeviceArchives(this._store, [this._marksFile]) {
    _readMarks();
    if (!supported) return;
    _lifecycle = AppLifecycleListener(onResume: refresh);
    refresh();
  }

  final LibraryStore _store;
  final File? _marksFile;
  AppLifecycleListener? _lifecycle;

  /// [DeviceArchive.key] tới thư mục kết quả.
  final _marks = <String, String>{};
  Future<void>? _running;
  var _again = false;
  var _disposed = false;

  DeviceStorage get _device => _store.library.device;
  bool get supported => _device.supported;

  /// Null khi chưa hỏi xong Android.
  bool? hasAccess;

  /// Null khi chưa tìm xong lần đầu.
  List<DeviceArchive>? items;

  Future<void> requestAccess() => _device.requestAccess();
  Future<void> openSettings() => _device.openSettings();

  /// Kiểm tra lại quyền rồi tìm lại. Đang tìm dở thì tìm thêm một lượt nữa.
  Future<void> refresh() {
    if (!supported) return Future.value();
    _again = true;
    return _running ??= _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    while (_again && !_disposed) {
      _again = false;
      await _refresh();
    }
  }

  Future<void> _refresh() async {
    final access = await _device.hasAccess();
    if (_disposed) return;
    if (!access) {
      hasAccess = false;
      items = null;
      notifyListeners();
      return;
    }
    final library = _store.library;
    final moved = await library.useDocuments();
    final roots = (await _device.places()).roots;
    if (_disposed) return;
    hasAccess = true;
    notifyListeners();
    if (moved) await _store.reload();
    final skip = [for (final root in library.roots) root.path];
    final found = await Isolate.run(() => findArchives(roots, skip: skip));
    if (_disposed) return;
    items = found;
    notifyListeners();
    // Sau cùng, vì chép thư viện lớn có thể mất vài phút.
    await library.migrate(onMoved: _store.reload);
  }

  /// Thư mục kết quả của [archive], nếu đã giải nén hết và vẫn còn đó.
  Directory? extracted(DeviceArchive archive) {
    final path = _marks[archive.key];
    if (path == null) return null;
    final folder = Directory(path);
    return folder.existsSync() ? folder : null;
  }

  void markExtracted(DeviceArchive archive, Directory folder) {
    _marks[archive.key] = folder.path;
    _saveMarks();
  }

  /// Thư mục kết quả vừa đổi tên.
  void folderRenamed(String from, String to) {
    var changed = false;
    _marks.updateAll((_, path) {
      if (path != from) return path;
      changed = true;
      return to;
    });
    if (changed) _saveMarks();
  }

  void _readMarks() {
    try {
      final data = jsonDecode(_marksFile!.readAsStringSync()) as Map;
      _marks.addAll(data.cast<String, String>());
      _marks.removeWhere((_, path) => !Directory(path).existsSync());
    } catch (_) {
      // Chưa có file, hoặc file hỏng: coi như chưa giải nén gì.
    }
  }

  void _saveMarks() {
    notifyListeners();
    try {
      _marksFile?.writeAsStringSync(jsonEncode(_marks));
    } on FileSystemException {
      // Dấu chỉ là thông tin phụ, mất cũng không sao.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle?.dispose();
    super.dispose();
  }
}

final _archiveName = RegExp(
  r'\.(rar|zip|7z|tar|tgz|gz|cbz|cbr|cb7|[r-z]\d{2})$',
  caseSensitive: false,
);

/// Tìm mọi file nén dưới [roots]. Bỏ qua thư mục ẩn, vùng riêng của các app
/// (Android/data, Android/obb) và các thư mục trong [skip].
List<DeviceArchive> findArchives(
  List<String> roots, {
  List<String> skip = const [],
}) {
  final ignored = {
    ...skip,
    for (final root in roots)
      for (final name in ['data', 'obb']) p.join(root, 'Android', name),
  };
  final sets = <String, List<File>>{};
  final waiting = [...roots];
  while (waiting.isNotEmpty) {
    final List<FileSystemEntity> children;
    try {
      children = Directory(waiting.removeLast()).listSync(followLinks: false);
    } on FileSystemException {
      continue; // Không được đọc, hoặc vừa bị xóa.
    }
    for (final child in children) {
      final name = p.basename(child.path);
      if (name.startsWith('.')) continue;
      if (child is Directory) {
        if (!ignored.contains(child.path)) waiting.add(child.path);
      } else if (child is File && _archiveName.hasMatch(name)) {
        final key = p.join(p.dirname(child.path), volumeSetOf(name) ?? name);
        (sets[key] ??= []).add(child);
      }
    }
  }
  return [for (final files in sets.values) ?_describe(files)]
    ..sort((a, b) => b.modified.compareTo(a.modified));
}

DeviceArchive? _describe(List<File> files) {
  final paths = orderVolumes([for (final file in files) file.path]);
  // Đuôi như .s01 chỉ là phần của bộ RAR khi có file .rar đi cùng.
  final first = p.extension(paths.first).toLowerCase();
  if (RegExp(r'^\.[r-z]\d{2}$').hasMatch(first)) return null;
  try {
    var size = 0;
    var modified = DateTime(0);
    for (final path in paths) {
      final stat = FileStat.statSync(path);
      if (stat.type == FileSystemEntityType.notFound) return null;
      size += stat.size;
      if (stat.modified.isAfter(modified)) modified = stat.modified;
    }
    if (size == 0) return null;
    return DeviceArchive(paths: paths, size: size, modified: modified);
  } on FileSystemException {
    return null;
  }
}
