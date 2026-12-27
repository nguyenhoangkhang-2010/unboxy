import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'models.dart';

/// Giới hạn độ dài tên file (byte UTF-8) trên Android và iOS.
const _maxNameBytes = 255;

// Bộ nhớ chung của Android không nhận các ký tự này, giống Windows.
final _illegalChars = Platform.isWindows || Platform.isAndroid
    ? RegExp(r'[\x00-\x1f<>:"|?*]')
    : RegExp(r'[\x00-\x1f]');

/// Biến đường dẫn trong file nén (không đáng tin) thành đường dẫn tương đối
/// an toàn: bỏ ổ đĩa, `/` đầu, `.` và `..`. Trả về null nếu không còn gì.
String? safeRelativePath(String raw) {
  final segments = <String>[];
  for (var segment
      in raw.replaceFirst(RegExp(r'^[A-Za-z]:'), '').split(RegExp(r'[/\\]'))) {
    segment = cleanName(segment);
    if (segment.isEmpty || segment == '.' || segment == '..') continue;
    segments.add(_fitName(segment));
  }
  return segments.isEmpty ? null : p.joinAll(segments);
}

/// [name] sau khi thay các ký tự mà bộ nhớ của máy không nhận.
String cleanName(String name) => name.replaceAll(_illegalChars, '_');

String _fitName(String name, [String suffix = '']) {
  final extension = p.extension(name);
  final keepExtension = utf8.encode(extension).length <= 32;
  final tail = '$suffix${keepExtension ? extension : ''}';
  final stem = keepExtension ? p.basenameWithoutExtension(name) : name;
  final budget = _maxNameBytes - utf8.encode(tail).length;
  final kept = StringBuffer();
  var used = 0;
  for (final rune in stem.runes) {
    final char = String.fromCharCode(rune);
    used += utf8.encode(char).length;
    if (used > budget) break;
    kept.write(char);
  }
  return '$kept$tail';
}

/// Đổi lỗi hệ thống file thành [ArchiveFailure].
ArchiveFailure failureFromIo(FileSystemException error) {
  final code = error.osError?.errorCode;
  final full = Platform.isWindows
      ? code == 112 || code == 39
      : code == 28; // ENOSPC
  return full
      ? const ArchiveFailure(FailureKind.noSpace)
      : ArchiveFailure(FailureKind.other, error.osError?.message ?? '');
}

/// Ghi các mục ra [root], đếm tiến độ và kiểm tra cờ hủy.
class OutputWriter {
  OutputWriter(this.root, this._cancelFlag, this._onProgress);

  final String root;
  final Pointer<Int32> _cancelFlag;
  final void Function(ExtractProgress) _onProgress;

  final failed = <FailedItem>[];
  var fileCount = 0;
  var skippedLinks = 0;

  var _bytesDone = 0;
  final _sinceReport = Stopwatch()..start();

  bool get cancelled => _cancelFlag.value != 0;

  void checkCancelled() {
    if (cancelled) throw const ArchiveFailure(FailureKind.cancelled);
  }

  void createDirectory(String rawPath) {
    final relative = safeRelativePath(rawPath);
    if (relative != null) {
      Directory(p.join(root, relative)).createSync(recursive: true);
    }
  }

  /// Tạo file mới. Mục trùng tên được đánh số, không ghi đè lên nhau.
  OutputFile createFile(String rawPath) {
    final relative = safeRelativePath(rawPath) ?? 'khong_ten';
    final wanted = p.join(root, relative);
    assert(p.isWithin(root, wanted));
    Directory(p.dirname(wanted)).createSync(recursive: true);
    var target = wanted;
    for (var n = 2; FileSystemEntity.typeSync(target) != _notFound; n++) {
      target = p.join(p.dirname(wanted), _fitName(p.basename(wanted), ' ($n)'));
    }
    return OutputFile._(this, rawPath, File(target));
  }

  void _wrote(int count, String path) {
    _bytesDone += count;
    if (_sinceReport.elapsedMilliseconds >= 100) {
      _sinceReport.reset();
      _onProgress(ExtractProgress(_bytesDone, path));
    }
  }

  ExtractReport report() => ExtractReport(
    fileCount: fileCount,
    failed: failed,
    skippedLinks: skippedLinks,
  );
}

const _notFound = FileSystemEntityType.notFound;

class OutputFile {
  OutputFile._(this._writer, this._rawPath, this.file)
    : _handle = file.openSync(mode: FileMode.writeOnly);

  final OutputWriter _writer;
  final String _rawPath;
  final File file;
  final RandomAccessFile _handle;
  var _unsynced = 0;

  void write(Uint8List chunk) {
    _writer.checkCancelled();
    _handle.writeFromSync(chunk);
    // File lớn thì kiểm tra dần, để máy hết chỗ là dừng sớm.
    _unsynced += chunk.length;
    if (_unsynced >= 32 << 20) {
      _handle.flushSync();
      _unsynced = 0;
    }
    _writer._wrote(chunk.length, _rawPath);
  }

  void finish(DateTime? modified) {
    // Bộ nhớ chung của Android nhận dữ liệu cả khi ổ đã đầy, và chỉ báo lỗi
    // lúc này. Bỏ dòng này thì file bị cụt mà không ai biết.
    _handle.flushSync();
    _handle.closeSync();
    if (modified != null) {
      try {
        file.setLastModifiedSync(modified);
      } on FileSystemException {
        // Ngày sửa đổi chỉ là thông tin phụ.
      }
    }
    _writer.fileCount++;
  }

  /// Đóng và xóa file viết dở.
  void discard() {
    _handle.closeSync();
    if (file.existsSync()) file.deleteSync();
  }
}

/// Chép và chắc chắn bản mới đã xuống ổ. [File.copySync] không gọi flush nên có
/// thể để lại file cụt khi hết chỗ, xem [OutputFile.finish].
void copyFile(File source, String target) {
  final input = source.openSync();
  final output = File(target).openSync(mode: FileMode.writeOnly);
  try {
    final buffer = Uint8List(1 << 20);
    var unsynced = 0;
    for (var n = input.readIntoSync(buffer); n > 0;) {
      output.writeFromSync(buffer, 0, n);
      unsynced += n;
      if (unsynced >= 32 << 20) {
        output.flushSync();
        unsynced = 0;
      }
      n = input.readIntoSync(buffer);
    }
    output.flushSync();
  } finally {
    input.closeSync();
    output.closeSync();
  }
}
