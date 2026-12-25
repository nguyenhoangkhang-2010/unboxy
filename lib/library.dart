import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'l10n.dart';
import 'archive/models.dart';

/// Nơi app lưu kết quả giải nén.
///
/// Trên iOS thư mục này hiện trong app Tệp. Trên Android nó là vùng riêng của
/// app, muốn đưa ra ngoài thì dùng [exportFolder].
class Library {
  Library(this.root, this._work);

  static Future<Library> open() async {
    final documents = await getApplicationDocumentsDirectory();
    final support = await getApplicationSupportDirectory();
    final root = Directory(p.join(documents.path, 'Extracted'));
    final work = Directory(p.join(support.path, 'extracting'));
    // Dọn phần dở dang nếu lần trước app bị tắt giữa chừng.
    if (await work.exists()) await work.delete(recursive: true);
    await work.create(recursive: true);
    await root.create(recursive: true);
    return Library(root, work);
  }

  static const _channel = MethodChannel('unboxy/storage');

  final Directory root;
  final Directory _work;

  String get workDir => _work.path;

  String newStagingDir() => p.join(
    _work.path,
    '${DateTime.now().microsecondsSinceEpoch}_${Random().nextInt(1 << 20)}',
  );

  /// Chuyển kết quả hoàn chỉnh từ [stagingDir] vào thư viện.
  Future<Directory> commit(String stagingDir, String title) async {
    var target = p.join(root.path, title);
    for (var n = 2; await FileSystemEntity.type(target) != _none; n++) {
      target = p.join(root.path, '$title ($n)');
    }
    final result = await Directory(p.join(stagingDir, 'out')).rename(target);
    await Directory(stagingDir).delete(recursive: true);
    return result;
  }

  static const _none = FileSystemEntityType.notFound;

  static bool get canExport => Platform.isAndroid;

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
