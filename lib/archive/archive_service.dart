import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

import 'koni_engine.dart';
import 'models.dart';
import 'output.dart';
import 'rar_engine.dart';
import 'volumes.dart';

export 'models.dart';

/// Đọc danh sách file bên trong, không giải nén ra đĩa (trừ lớp gzip, được
/// bung tạm vào [workDir] rồi xóa).
Future<ArchiveListing> listArchive(
  List<String> paths, {
  required String workDir,
  String? password,
}) => Isolate.run(() async {
  final volumes = orderVolumes(paths);
  try {
    final head = _readHead(volumes.first);
    if (_isRar(head)) return listRar(volumes, password);
    if (!isGzip(head)) return await listKoni(volumes.first, password);
    return await _withGunzipped(volumes.first, workDir, () {}, (
      unpacked,
    ) async {
      if (await isTar(unpacked)) return listKoni(unpacked, password);
      return ArchiveListing([
        ArchiveItem(
          path: gzipInnerName(volumes.first),
          index: 0,
          size: File(unpacked).lengthSync(),
          isDirectory: false,
          isEncrypted: false,
        ),
      ]);
    });
  } on FileSystemException catch (error) {
    throw failureFromIo(error);
  }
});

/// Một lần giải nén đang chạy trong isolate riêng.
class ExtractTask {
  ExtractTask._(this._cancelFlag);

  /// Giải nén vào [stagingDir]. Khi lỗi hoặc bị hủy, thư mục này bị xóa.
  ///
  /// [only] là [ArchiveItem.index] của các file cần lấy; null là lấy tất cả.
  factory ExtractTask.start(
    List<String> paths, {
    required String stagingDir,
    required void Function(ExtractProgress) onProgress,
    String? password,
    Set<int>? only,
  }) {
    final task = ExtractTask._(calloc<Int32>());
    task.result = task._run(paths, stagingDir, password, only, onProgress);
    return task;
  }

  final Pointer<Int32> _cancelFlag;
  late final Future<ExtractReport> result;
  Isolate? _isolate;
  var _finished = false;
  var _isRarTask = false;

  void cancel() {
    if (_finished) return;
    _cancelFlag.value = 1;
    // Một khối 7z lớn được giải nén liền mạch, không kịp đọc cờ hủy. RAR thì
    // luôn đọc cờ sau mỗi khối, và không được dừng giữa mã C++.
    if (!_isRarTask) {
      Timer(const Duration(seconds: 2), () {
        if (!_finished) _isolate?.kill(priority: Isolate.immediate);
      });
    }
  }

  Future<ExtractReport> _run(
    List<String> paths,
    String stagingDir,
    String? password,
    Set<int>? only,
    void Function(ExtractProgress) onProgress,
  ) async {
    final port = ReceivePort();
    try {
      final volumes = orderVolumes(paths);
      _isRarTask = _isRar(_readHead(volumes.first));
      Directory(stagingDir).createSync(recursive: true);
      _isolate = await Isolate.spawn(_extractInIsolate, (
        port: port.sendPort,
        volumes: volumes,
        stagingDir: stagingDir,
        password: password,
        only: only,
        cancelFlag: _cancelFlag.address,
      ), onExit: port.sendPort);

      Object? outcome;
      await for (final message in port) {
        if (message is ExtractProgress) {
          onProgress(message);
        } else if (message == null) {
          break; // isolate đã thoát
        } else {
          outcome = message;
        }
      }
      if (outcome is ExtractReport) return outcome;
      if (outcome is ArchiveFailure) throw outcome;
      throw ArchiveFailure(
        _cancelFlag.value != 0 ? FailureKind.cancelled : FailureKind.tooLarge,
      );
    } on FileSystemException catch (error) {
      _deleteQuietly(stagingDir);
      throw failureFromIo(error);
    } catch (_) {
      _deleteQuietly(stagingDir);
      rethrow;
    } finally {
      _finished = true;
      port.close();
      calloc.free(_cancelFlag);
    }
  }
}

typedef _Job = ({
  SendPort port,
  List<String> volumes,
  String stagingDir,
  String? password,
  Set<int>? only,
  int cancelFlag,
});

Future<void> _extractInIsolate(_Job job) async {
  try {
    final output = OutputWriter(
      p.join(job.stagingDir, 'out'),
      Pointer.fromAddress(job.cancelFlag),
      job.port.send,
    );
    Directory(output.root).createSync(recursive: true);
    final report = await _extract(job, output);
    if (report.fileCount == 0 && report.failed.isNotEmpty) {
      throw ArchiveFailure(report.failed.first.kind);
    }
    job.port.send(report);
  } on ArchiveFailure catch (failure) {
    job.port.send(failure);
  } on FileSystemException catch (error) {
    job.port.send(failureFromIo(error));
  } catch (error) {
    job.port.send(ArchiveFailure(FailureKind.other, '$error'));
  }
}

Future<ExtractReport> _extract(_Job job, OutputWriter output) async {
  final path = job.volumes.first;
  final head = _readHead(path);
  if (_isRar(head)) {
    return extractRar(job.volumes, job.password, job.only, output);
  }
  if (!isGzip(head)) return extractKoni(path, job.password, job.only, output);
  return _withGunzipped(path, job.stagingDir, output.checkCancelled, (
    unpacked,
  ) async {
    if (await isTar(unpacked)) {
      return extractKoni(unpacked, job.password, job.only, output);
    }
    final file = output.createFile(gzipInnerName(path))..finish(null);
    file.file.deleteSync();
    File(unpacked).renameSync(file.file.path);
    return output.report();
  });
}

Future<T> _withGunzipped<T>(
  String path,
  String workDir,
  void Function() checkCancelled,
  Future<T> Function(String unpacked) body,
) async {
  final temp = Directory(workDir).createTempSync('gz');
  try {
    final unpacked = p.join(temp.path, 'data');
    await gunzip(path, unpacked, checkCancelled);
    return await body(unpacked);
  } finally {
    _deleteQuietly(temp.path);
  }
}

Uint8List _readHead(String path) {
  final file = File(path).openSync();
  try {
    return file.readSync(8);
  } finally {
    file.closeSync();
  }
}

/// "Rar!\x1a\x07": chung cho RAR4 và RAR5.
bool _isRar(Uint8List head) =>
    head.length >= 6 &&
    head[0] == 0x52 &&
    head[1] == 0x61 &&
    head[2] == 0x72 &&
    head[3] == 0x21 &&
    head[4] == 0x1a &&
    head[5] == 0x07;

void _deleteQuietly(String path) {
  try {
    Directory(path).deleteSync(recursive: true);
  } on FileSystemException {
    // Phần sót lại được dọn ở lần mở app sau.
  }
}
