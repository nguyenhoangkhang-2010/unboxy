/// Đọc ZIP, 7z, TAR và GZIP.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:koni_archive/io.dart';
import 'package:koni_archive_core/koni_archive_core.dart' as core;
import 'package:path/path.dart' as p;

import 'models.dart';
import 'output.dart';
import 'volumes.dart';

/// Khối 7z được giải nén trọn trong RAM, nên cần chặn trước khi app bị hệ
/// điều hành tắt vì hết bộ nhớ.
const _maxBlockInMemory = 512 * 1024 * 1024;
const _maxEntries = 200000;

bool isGzip(Uint8List head) =>
    head.length > 2 && head[0] == 0x1f && head[1] == 0x8b;

Future<ArchiveListing> listKoni(String path, String? password) =>
    _guard(() async {
      final archive = await _open(path, password);
      try {
        return ArchiveListing([
          for (final (index, entry) in archive.entries.indexed)
            if (entry.path.isNotEmpty)
              ArchiveItem(
                index: index,
                path: entry.path,
                size: entry.uncompressedSize,
                isDirectory: entry.isDirectory,
                isEncrypted: entry.isEncrypted,
              ),
        ]);
      } finally {
        await archive.close();
      }
    });

Future<ExtractReport> extractKoni(
  String path,
  String? password,
  Set<int>? only,
  OutputWriter output,
) => _guard(() async {
  final archive = await _open(path, password);
  var decryptedOne = false;
  try {
    for (final (index, entry) in archive.entries.indexed) {
      output.checkCancelled();
      if (only != null && !only.contains(index)) continue;
      if (entry.isDirectory) {
        output.createDirectory(entry.path);
        continue;
      }
      if (!entry.isFile) {
        output.skippedLinks++;
        continue;
      }
      final file = output.createFile(entry.path);
      try {
        await for (final chunk in archive.openRead(entry)) {
          file.write(chunk);
        }
        file.finish(entry.modified);
        decryptedOne |= entry.isEncrypted;
      } on core.ArchiveException catch (error) {
        file.discard();
        final failure = _translate(error);
        final kind = failure.kind;
        if (kind == FailureKind.needPassword && password == null ||
            kind == FailureKind.wrongPassword) {
          throw failure;
        }
        if (kind == FailureKind.corrupt && entry.isEncrypted && !decryptedOne) {
          // 7z không có mã kiểm tra mật khẩu, sai mật khẩu chỉ ra dữ liệu rác.
          throw const ArchiveFailure(FailureKind.wrongPassword);
        }
        output.failed.add(
          FailedItem(
            entry.path,
            kind == FailureKind.needPassword ? FailureKind.unsupported : kind,
          ),
        );
      } catch (_) {
        file.discard();
        rethrow;
      }
    }
    return output.report();
  } finally {
    await archive.close();
  }
});

/// Giải nén gzip ra [unpackedPath] bằng zlib của hệ thống, theo từng khối.
Future<void> gunzip(
  String path,
  String unpackedPath,
  void Function() checkCancelled,
) async {
  final sink = File(unpackedPath).openSync(mode: FileMode.writeOnly);
  try {
    await for (final chunk in File(path).openRead().transform(gzip.decoder)) {
      checkCancelled();
      sink.writeFromSync(chunk);
    }
    sink.flushSync(); // Xem OutputFile.finish.
  } on FormatException {
    throw const ArchiveFailure(FailureKind.corrupt);
  } finally {
    sink.closeSync();
  }
}

/// Sau khi bỏ lớp gzip, bên trong là TAR hay chỉ là một file đơn?
Future<bool> isTar(String path) async {
  final source = await FileByteSource.open(path);
  try {
    final format = await builtInFormats.detect(source);
    return format?.name == 'tar';
  } finally {
    await source.close();
  }
}

/// `anh.jpg.gz` → `anh.jpg`.
String gzipInnerName(String path) => archiveTitle(p.basename(path));

/// Dùng thẳng reader thay cho lớp `Archive`: `Archive.openRead` để lọt các lỗi
/// như "thiếu mật khẩu" ra ngoài stream, làm sập cả isolate.
class _OpenArchive {
  _OpenArchive(this._reader, this._source);

  final core.ArchiveReader _reader;
  final core.ByteSource _source;

  List<core.ArchiveEntry> get entries => _reader.entries;
  Stream<Uint8List> openRead(core.ArchiveEntry entry) =>
      _reader.openRead(entry);

  Future<void> close() async {
    await _reader.close();
    await _source.close();
  }
}

Future<_OpenArchive> _open(String path, String? password) async {
  final source = await FileByteSource.open(path);
  try {
    final reader = await builtInFormats.openReader(
      source,
      options: core.ArchiveReadOptions(
        password: password,
        maxEntryCount: _maxEntries,
        maxContainerDecodeSize: _maxBlockInMemory,
      ),
    );
    return _OpenArchive(reader, source);
  } catch (_) {
    await source.close();
    rethrow;
  }
}

Future<T> _guard<T>(Future<T> Function() body) async {
  try {
    return await body();
  } on core.ArchiveException catch (error) {
    throw _translate(error);
  }
}

ArchiveFailure _translate(core.ArchiveException error) => switch (error) {
  core.InvalidPasswordException() => const ArchiveFailure(
    FailureKind.wrongPassword,
  ),
  core.EncryptedArchiveException() => const ArchiveFailure(
    FailureKind.needPassword,
  ),
  core.CorruptArchiveException() => const ArchiveFailure(FailureKind.corrupt),
  core.SizeLimitExceededException() => const ArchiveFailure(
    FailureKind.tooLarge,
  ),
  core.UnsupportedFeatureException() || core.UnsupportedFormatException() =>
    const ArchiveFailure(FailureKind.unsupported),
  _ => ArchiveFailure(FailureKind.other, error.message),
};
