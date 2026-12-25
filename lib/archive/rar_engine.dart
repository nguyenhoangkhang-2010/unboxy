/// Đọc RAR bằng mã nguồn UnRAR chính thức qua FFI.
///
/// Dữ liệu được nhận từng khối trong callback và tự ghi ra đĩa, nên bộ nhớ
/// không phụ thuộc vào kích thước file và UnRAR không tự tạo đường dẫn nào.
library;

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
// Gói unrar chỉ công khai lớp giải nén đơn giản (không có tiến độ, hủy, hay
// chỉ định phần tiếp theo), nên dùng thẳng binding. Phiên bản được ghim trong
// pubspec.yaml.
// ignore: implementation_imports
import 'package:unrar/src/unrar_bindings.dart' as rar;

import 'models.dart';
import '../l10n.dart';
import 'output.dart';

typedef _Callback = Int Function(UnsignedInt, IntPtr, IntPtr, IntPtr);

const _changeVolumeAnsi = 0, _processData = 1;
const _changeVolume = 3, _needPassword = 4;
const _volumeAsk = 0;
const _archiveIsVolume = 0x0001, _archiveFirstVolume = 0x0100;
const _entryEncrypted = 0x04, _entryDirectory = 0x20;
const _redirHardLink = 4, _redirFileCopy = 5;
const _nameCapacity = 0x10000;

ArchiveListing listRar(List<String> volumes, String? password) {
  final archive = _RarArchive(volumes, password);
  try {
    archive.open(rar.RAR_OM_LIST);
    final items = <ArchiveItem>[];
    while (archive.next()) {
      final header = archive.header;
      items.add(
        ArchiveItem(
          index: items.length,
          path: archive.name,
          size: header.UnpSizeHigh << 32 | header.UnpSize,
          isDirectory: header.Flags & _entryDirectory != 0,
          isEncrypted: header.Flags & _entryEncrypted != 0,
        ),
      );
      archive.checked(archive.process(rar.RAR_SKIP));
    }
    return ArchiveListing(items);
  } finally {
    archive.close();
  }
}

ExtractReport extractRar(
  List<String> volumes,
  String? password,
  Set<int>? only,
  OutputWriter output,
) {
  // Bản gốc không được chọn nhưng có bản sao được chọn: lấy ra tạm.
  final originals = only == null
      ? const <int>{}
      : _missingOriginals(volumes, password, only);
  final borrowed = <File>[];
  var remaining = only == null ? -1 : only.length + originals.length;
  final archive = _RarArchive(volumes, password);
  final written = <String, File>{};
  var decryptedOne = false;
  try {
    archive.open(rar.RAR_OM_EXTRACT);
    for (var index = 0; remaining != 0; index++) {
      output.checkCancelled();
      try {
        if (!archive.next()) break;
      } on ArchiveFailure catch (failure) {
        // Phần đuôi hỏng: giữ lại những gì đã giải nén được.
        if (failure.kind != FailureKind.corrupt || output.fileCount == 0) {
          rethrow;
        }
        output.failed.add(FailedItem('…', failure.kind));
        break;
      }
      final header = archive.header;
      final name = archive.name;
      final encrypted = header.Flags & _entryEncrypted != 0;
      final borrow = originals.contains(index);

      if (only != null) {
        if (!borrow && !only.contains(index)) {
          if (header.RedirType != 0) {
            // Bản sao khác có thể trỏ tới bản sao này.
            final original = written[archive.redirectName];
            if (original != null) written[name] = original;
          }
          // File nén kiểu solid vẫn phải giải mã phần bỏ qua, có thể rất lâu.
          final code = archive.process(
            rar.RAR_SKIP,
            onData: (_) => output.checkCancelled(),
          );
          if (code == rar.ERAR_SUCCESS) continue;
          final failure = archive.failure(code);
          // Hỏng ở file không chọn thì thôi; nếu ảnh hưởng tới file được chọn,
          // lỗi sẽ hiện ra ở chính file đó.
          if (failure.kind == FailureKind.corrupt ||
              failure.kind == FailureKind.unsupported) {
            continue;
          }
          throw failure;
        }
        remaining--;
      }

      if (header.Flags & _entryDirectory != 0) {
        output.createDirectory(name);
        archive.checked(archive.process(rar.RAR_SKIP));
        continue;
      }
      if (header.RedirType == _redirHardLink ||
          header.RedirType == _redirFileCopy) {
        final original = written[archive.redirectName];
        archive.checked(archive.process(rar.RAR_SKIP));
        if (original == null) {
          output.failed.add(FailedItem(name, FailureKind.corrupt));
        } else {
          final copy = output.createFile(name);
          copy.finish(null);
          copyFile(original, copy.file.path);
          written[name] = copy.file;
        }
        continue;
      }
      if (header.RedirType != 0 || archive.isUnixSymlink) {
        output.skippedLinks++;
        archive.checked(archive.process(rar.RAR_SKIP));
        continue;
      }

      final modified = archive.modified;
      final file = output.createFile(borrow ? 'ban_goc_$index' : name);
      final int code;
      try {
        // RAR_TEST giải nén và kiểm tra checksum mà không tự ghi file.
        code = archive.process(rar.RAR_TEST, onData: file.write);
      } catch (_) {
        file.discard();
        rethrow;
      }
      if (code == rar.ERAR_SUCCESS) {
        file.finish(modified);
        written[name] = file.file;
        if (borrow) borrowed.add(file.file);
        decryptedOne |= encrypted;
        continue;
      }
      file.discard();
      final failure = archive.failure(code);
      if (failure.kind == FailureKind.corrupt && encrypted && !decryptedOne) {
        // RAR4 không có mã kiểm tra mật khẩu, sai mật khẩu chỉ ra dữ liệu rác.
        throw const ArchiveFailure(FailureKind.wrongPassword);
      }
      if (failure.kind != FailureKind.corrupt &&
          failure.kind != FailureKind.unsupported) {
        throw failure;
      }
      if (!borrow) output.failed.add(FailedItem(name, failure.kind));
    }
    for (final file in borrowed) {
      file.deleteSync();
      output.fileCount--;
    }
    return output.report();
  } finally {
    archive.close();
  }
}

/// Các file không nằm trong [only] nhưng là bản gốc của một file trong đó.
///
/// RAR5 có thể lưu hai file giống hệt nhau thành một bản gốc và một tham chiếu.
Set<int> _missingOriginals(
  List<String> volumes,
  String? password,
  Set<int> only,
) {
  final archive = _RarArchive(volumes, password);
  final byName = <String, int>{};
  final originals = <int>{};
  try {
    archive.open(rar.RAR_OM_LIST);
    for (var index = 0; archive.next(); index++) {
      final type = archive.header.RedirType;
      final isCopy = type == _redirHardLink || type == _redirFileCopy;
      final source = isCopy ? byName[archive.redirectName] : index;
      // Bản sao của bản sao thì trỏ thẳng về bản gốc đầu tiên.
      if (source != null) byName[archive.name] = source;
      if (isCopy && source != null && only.contains(index)) {
        originals.add(source);
      }
      archive.checked(archive.process(rar.RAR_SKIP));
    }
  } on ArchiveFailure {
    // Lỗi thật sẽ được báo khi giải nén.
  } finally {
    archive.close();
  }
  return originals.difference(only);
}

class _RarArchive {
  _RarArchive(this._volumes, this._password);

  final List<String> _volumes;
  final String? _password;

  final _arena = Arena(calloc);
  late final _callback = NativeCallable<_Callback>.isolateLocal(
    _onEvent,
    exceptionalReturn: -1,
  );
  late final Pointer<rar.RARHeaderDataEx> _header;
  Pointer<Void> _handle = nullptr;
  void Function(Uint8List)? _onData;
  Object? _callbackError;
  StackTrace? _callbackStack;
  String? _missingVolume;
  var _passwordAsked = false;
  var _headerRead = false;

  rar.RARHeaderDataEx get header => _header.ref;
  String get name => _fromWide(header.FileNameEx, _nameCapacity);
  String get redirectName => _fromWide(header.RedirName, _nameCapacity);

  bool get isUnixSymlink =>
      header.HostOS == 3 && header.FileAttr & 0xF000 == 0xA000;

  DateTime? get modified {
    // FILETIME: số bước 100 ns tính từ 1601-01-01 UTC.
    final ticks = header.MtimeHigh << 32 | header.MtimeLow;
    if (ticks == 0) return null;
    return DateTime.fromMicrosecondsSinceEpoch(
      ticks ~/ 10 - 11644473600000000,
      isUtc: true,
    );
  }

  void open(int mode) {
    final data = _arena<rar.RAROpenArchiveDataEx>();
    data.ref
      ..ArcNameW = _toWide(_volumes.first)
      ..OpenMode = mode
      ..Callback = _callback.nativeFunction;
    _handle = rar.RAROpenArchiveEx(data);
    final code = data.ref.OpenResult;
    if (code != rar.ERAR_SUCCESS || _handle == nullptr) {
      throw _headerFailure(code);
    }
    if (data.ref.Flags & _archiveIsVolume != 0 &&
        data.ref.Flags & _archiveFirstVolume == 0) {
      throw const ArchiveFailure(FailureKind.missingVolume, 'part1');
    }
    _header = _arena<rar.RARHeaderDataEx>();
    _header.ref
      ..FileNameEx = _arena<WChar>(_nameCapacity)
      ..FileNameExSize = _nameCapacity
      ..RedirName = _arena<WChar>(_nameCapacity)
      ..RedirNameSize = _nameCapacity;
  }

  bool next() {
    final code = rar.RARReadHeaderEx(_handle, _header);
    if (code == rar.ERAR_END_ARCHIVE) return false;
    if (code != rar.ERAR_SUCCESS) throw _headerFailure(code);
    _headerRead = true;
    return true;
  }

  /// Khi tên file bị mã hóa, sai mật khẩu RAR4 làm header đầu tiên thành rác.
  ArchiveFailure _headerFailure(int code) {
    final reason = failure(code);
    return reason.kind == FailureKind.corrupt && _passwordAsked && !_headerRead
        ? const ArchiveFailure(FailureKind.wrongPassword)
        : reason;
  }

  int process(int operation, {void Function(Uint8List)? onData}) {
    _onData = onData;
    try {
      final code = rar.RARProcessFileW(_handle, operation, nullptr, nullptr);
      if (_callbackError case final error?) {
        Error.throwWithStackTrace(error, _callbackStack!);
      }
      return code;
    } finally {
      _onData = null;
    }
  }

  void checked(int code) {
    if (code != rar.ERAR_SUCCESS) throw failure(code);
  }

  ArchiveFailure failure(int code) {
    if (_missingVolume case final name?) {
      return ArchiveFailure(FailureKind.missingVolume, name);
    }
    return switch (code) {
      rar.ERAR_MISSING_PASSWORD => const ArchiveFailure(
        FailureKind.needPassword,
      ),
      rar.ERAR_BAD_PASSWORD => const ArchiveFailure(FailureKind.wrongPassword),
      rar.ERAR_BAD_DATA ||
      rar.ERAR_BAD_ARCHIVE ||
      rar.ERAR_EREAD => const ArchiveFailure(FailureKind.corrupt),
      rar.ERAR_UNKNOWN_FORMAT ||
      rar.ERAR_EREFERENCE => const ArchiveFailure(FailureKind.unsupported),
      rar.ERAR_NO_MEMORY ||
      rar.ERAR_LARGE_DICT => const ArchiveFailure(FailureKind.tooLarge),
      _ => ArchiveFailure(
        FailureKind.other,
        tr('UnRAR error code: $code.', 'Mã lỗi UnRAR: $code.'),
      ),
    };
  }

  void close() {
    if (_handle != nullptr) rar.RARCloseArchive(_handle);
    _handle = nullptr;
    _callback.close();
    _arena.releaseAll();
  }

  int _onEvent(int message, int userData, int p1, int p2) {
    switch (message) {
      case _processData:
        try {
          _onData?.call(Pointer<Uint8>.fromAddress(p1).asTypedList(p2));
          return 1;
        } catch (error, stack) {
          // Không ném xuyên qua mã C++: dừng UnRAR rồi ném lại ở process().
          _callbackError = error;
          _callbackStack = stack;
          return -1;
        }
      case _needPassword:
        final password = _password;
        if (password == null) return -1;
        _passwordAsked = true;
        final units = _wideUnits(password);
        if (units.length >= p2) return -1;
        _writeWide(Pointer.fromAddress(p1), units);
        return 1;
      case _changeVolumeAnsi:
        // Bản WCHAR được gọi trước và đã xử lý xong.
        return p2 == _volumeAsk ? -1 : 1;
      case _changeVolume:
        if (p2 != _volumeAsk) return 1;
        // Các file được chọn có thể nằm ở những thư mục tạm khác nhau, nên
        // tìm phần tiếp theo theo tên trong danh sách đã chọn.
        final buffer = Pointer<WChar>.fromAddress(p1);
        final wanted = p.basename(_fromWide(buffer, _nameCapacity));
        for (final path in _volumes) {
          if (p.basename(path).toLowerCase() == wanted.toLowerCase()) {
            _writeWide(buffer, _wideUnits(path));
            return 1;
          }
        }
        _missingVolume = wanted;
        return -1;
      default:
        return -1;
    }
  }

  // wchar_t là UTF-16 trên Windows, UTF-32 trên Android và iOS.
  static List<int> _wideUnits(String value) =>
      sizeOf<WChar>() == 2 ? value.codeUnits : value.runes.toList();

  static void _writeWide(Pointer<WChar> target, List<int> units) {
    for (var i = 0; i < units.length; i++) {
      target[i] = units[i];
    }
    target[units.length] = 0;
  }

  Pointer<WChar> _toWide(String value) {
    final units = _wideUnits(value);
    final pointer = _arena<WChar>(units.length + 1);
    _writeWide(pointer, units);
    return pointer;
  }

  static String _fromWide(Pointer<WChar> pointer, int capacity) {
    final units = <int>[];
    for (var i = 0; i < capacity && pointer[i] != 0; i++) {
      units.add(pointer[i]);
    }
    return String.fromCharCodes(units);
  }
}
