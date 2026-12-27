import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'l10n.dart';
import 'archive/models.dart';
import 'archive/output.dart';
import 'device_storage.dart';

/// Nơi app lưu kết quả giải nén.
///
/// Trên iOS thư mục này hiện trong app Tệp. Trên Android nó là vùng riêng của
/// app, cho đến khi người dùng cho phép và [keepIn] chuyển sang Documents.
class Library {
  Library(this._root, this._work, {this.device = const DeviceStorage()})
    : privateRoot = _root;

  static Future<Library> open() async {
    final documents = await getApplicationDocumentsDirectory();
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(documents.path, 'Extracted'));
    final work = Directory(p.join(support.path, 'extracting'));
    // Dọn phần dở dang nếu lần trước app bị tắt giữa chừng.
    if (await work.exists()) await work.delete(recursive: true);
    await work.create(recursive: true);
    await root.create(recursive: true);
    final library = Library(root, work);
    if (await library.device.hasAccess()) await library.useDocuments();
    return library;
  }

  /// Lưu kết quả vào `Documents/Unboxy`, để gỡ app không mất file. Cần có
  /// quyền xem bộ nhớ. Trả về true nếu vừa đổi chỗ.
  Future<bool> useDocuments() async {
    final places = await device.places();
    return keepIn(Directory(p.join(places.documents, 'Unboxy')));
  }

  /// [path] nằm ở bộ nhớ chung, app khác cũng nhìn thấy.
  static bool isShared(String path) => path.startsWith('/storage/');

  static const _channel = MethodChannel('unboxy/storage');

  final DeviceStorage device;
  final Directory privateRoot;
  Directory _root;
  Directory _work;

  /// Nơi kết quả mới được lưu vào.
  Directory get root => _root;

  /// Mọi nơi đang có kết quả: phần cũ có thể còn nằm ở [privateRoot].
  List<Directory> get roots => [
    _root,
    if (_root.path != privateRoot.path) privateRoot,
  ];

  String get workDir => _work.path;

  String newStagingDir() => p.join(
    _work.path,
    '${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(1 << 20)}',
  );

  /// Phần đang giải nén dở nằm cạnh kết quả, để khi xong chỉ cần đổi tên.
  static const workName = '.extracting';

  /// Từ giờ lưu kết quả vào [folder]. Trả về true nếu vừa đổi chỗ.
  Future<bool> keepIn(Directory folder) async {
    if (folder.path == _root.path) return false;
    final work = Directory(p.join(folder.path, workName));
    try {
      if (await work.exists()) await work.delete(recursive: true);
      await work.create(recursive: true);
    } on FileSystemException {
      return false; // Vẫn dùng chỗ cũ.
    }
    _root = folder;
    _work = work;
    return true;
  }

  /// Chuyển kết quả cũ từ vùng riêng sang [root]. Mục nào chưa chuyển được thì
  /// vẫn nằm nguyên ở chỗ cũ và vẫn hiện trong thư viện.
  Future<void> migrate({required Future<void> Function() onMoved}) async {
    if (_root.path == privateRoot.path) return;
    try {
      final old = [
        await for (final item in privateRoot.list(followLinks: false))
          (item, (await item.stat()).changed),
      ]..sort((a, b) => a.$2.compareTo(b.$2)); // Giữ thứ tự cũ, mới.
      for (final (item, _) in old) {
        await _place(item.path, p.basename(item.path));
        await onMoved();
      }
    } on FileSystemException {
      // Thường là hết chỗ trống. Lần mở sau thử lại.
    }
  }

  /// Chuyển kết quả hoàn chỉnh từ [stagingDir] vào thư viện.
  Future<Directory> commit(String stagingDir, String title) async {
    final target = await _place(p.join(stagingDir, 'out'), title);
    await Directory(stagingDir).delete(recursive: true);
    return Directory(target);
  }

  /// Chuyển [source] vào [root] dưới tên [name], đánh số nếu trùng.
  Future<String> _place(String source, String name) {
    final target = p.join(_root.path, cleanName(name));
    final temp = p.join(newStagingDir(), 'copy');
    return Isolate.run(() => _move(source, target, temp));
  }

  static bool get canExport => Platform.isAndroid;

  /// Mở [path] bằng app khác trong máy.
  static Future<ResultType> openFile(String path) async {
    if (!Platform.isAndroid) return (await OpenFilex.open(path)).type;
    return switch (await _channel.invokeMethod<String>('openFile', path)) {
      'done' => ResultType.done,
      'noApp' => ResultType.noAppToOpen,
      _ => ResultType.error,
    };
  }

  /// Hỏi nơi lưu rồi chép [folder] vào đó. Trả về false nếu người dùng thôi.
  static Future<bool> exportFolder(Directory folder) async =>
      await _channel.invokeMethod<bool>('exportFolder', folder.path) ?? false;

  /// Gọi [onReady] mỗi khi app khác gửi file đến lúc app đang chạy.
  static void listenIncoming(void Function() onReady) =>
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'incomingReady') onReady();
      });

  /// Lấy file nén mà app khác vừa mở bằng app này, nếu có (chỉ Android).
  static Future<IncomingFiles?> takeIncoming() async {
    if (!Platform.isAndroid) return null;
    final data = await _channel.invokeMapMethod<String, Object?>(
      'takeIncoming',
    );
    if (data == null) return null;
    return IncomingFiles(
      Directory(data['dir']! as String),
      (data['paths']! as List).cast<String>(),
    );
  }

  /// Xóa bản sao tạm mà bộ chọn file tạo ra.
  static Future<void> clearPickedCopies() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        await FilePicker.clearTemporaryFiles();
      } on PlatformException {
        // Hệ điều hành sẽ tự dọn thư mục tạm.
      }
    }
  }
}

/// Đổi tên [source] thành [target]. Hai nơi khác phân vùng thì chép đủ vào
/// [temp] trước, nên không bao giờ có bản dở dang ở [target].
String _move(String source, String target, String temp) {
  final free = _freePath(target);
  final item = FileSystemEntity.isDirectorySync(source)
      ? Directory(source)
      : File(source);
  try {
    return item.renameSync(free).path;
  } on FileSystemException {
    try {
      Directory(p.dirname(temp)).createSync(recursive: true);
      _copy(item, temp);
      (item is Directory ? Directory(temp) : File(temp)).renameSync(free);
    } finally {
      final dir = Directory(p.dirname(temp));
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    }
    item.deleteSync(recursive: true);
    return free;
  }
}

void _copy(FileSystemEntity source, String target) {
  if (source is Directory) {
    Directory(target).createSync();
    for (final child in source.listSync(followLinks: false)) {
      final name = cleanName(p.basename(child.path));
      _copy(child, _freePath(p.join(target, name)));
    }
  } else if (source is File) {
    copyFile(source, target);
    final copy = File(target);
    try {
      copy.setLastModifiedSync(source.lastModifiedSync());
    } on FileSystemException {
      // Ngày sửa đổi chỉ là thông tin phụ.
    }
  }
}

String _freePath(String wanted) {
  var path = wanted;
  for (
    var n = 2;
    FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;
    n++
  ) {
    path = '$wanted ($n)';
  }
  return path;
}

/// Giữ app chạy khi người dùng rời đi giữa lúc giải nén, kèm thông báo tiến độ
/// (chỉ Android). Lỗi ở đây không được làm hỏng việc giải nén.
class BackgroundGuard {
  BackgroundGuard(this._title) {
    _call(
      'extractionStarted',
      tr('Extracting $_title', 'Đang giải nén $_title'),
    );
    // Việc ngắn thì không cần hỏi quyền hiện thông báo.
    _askTimer = Timer(
      const Duration(seconds: 2),
      () => _call('askNotifications'),
    );
  }

  final String _title;
  late final Timer _askTimer;
  final _sinceUpdate = Stopwatch()..start();
  var _percent = 0;

  void update(double fraction) {
    final percent = (fraction * 100).clamp(0, 100).floor();
    if (percent == _percent || _sinceUpdate.elapsedMilliseconds < 1000) return;
    _percent = percent;
    _sinceUpdate.reset();
    _call('extractionProgress', percent);
  }

  void succeeded(ExtractReport report) => _end(
    tr('Finished extracting $_title', 'Đã giải nén xong $_title'),
    report.failed.isEmpty
        ? tr(
            '${plural(report.fileCount, 'file')}. Tap to view.',
            '${report.fileCount} file. Bấm để xem.',
          )
        : tr(
            '${plural(report.fileCount, 'file')} done, '
                '${report.failed.length} could not be extracted.',
            '${report.fileCount} file xong, '
                '${report.failed.length} file không giải nén được.',
          ),
  );

  void failed(String reason) => _end(
    tr('Could not extract $_title', 'Không giải nén được $_title'),
    reason,
  );

  /// Người dùng tự hủy: dừng mà không báo gì.
  void cancelled() => _end();

  /// Android chỉ hiện thông báo kết quả khi app không ở trên màn hình.
  void _end([String? title, String? text]) {
    _askTimer.cancel();
    _call('extractionEnded', {'title': title, 'text': text});
  }

  static Future<void> _call(String method, [Object? argument]) async {
    if (!Platform.isAndroid) return;
    try {
      await Library._channel.invokeMethod<void>(method, argument);
    } on PlatformException {
      // Giải nén vẫn tiếp tục, chỉ thiếu thông báo.
    }
  }
}

/// Bản sao tạm của file nhận từ app khác. Xóa [dir] khi dùng xong.
class IncomingFiles {
  const IncomingFiles(this.dir, this.paths);

  final Directory dir;
  final List<String> paths;
}

/// Mục con của [folder], thư mục đứng trước, rồi theo tên.
Future<List<FileSystemEntity>> listFolder(Directory folder) async {
  final items = await folder.list(followLinks: false).toList();
  items.sort((a, b) {
    if ((a is Directory) != (b is Directory)) return a is Directory ? -1 : 1;
    return p
        .basename(a.path)
        .toLowerCase()
        .compareTo(p.basename(b.path).toLowerCase());
  });
  return items;
}

String formatSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  var value = bytes / 1024;
  var unit = 0;
  const units = ['KB', 'MB', 'GB', 'TB'];
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  final text = value.toStringAsFixed(value < 10 ? 1 : 0);
  return '${isVietnamese ? text.replaceAll('.', ',') : text} ${units[unit]}';
}
