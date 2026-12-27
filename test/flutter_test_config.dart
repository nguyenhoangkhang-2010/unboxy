import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Flutter tự chạy hàm này trước mỗi file test.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  if (Platform.isLinux) _useUtf8();
  await testMain();
}

/// Trên Linux, UnRAR đổi tên file sang byte theo ngôn ngữ của tiến trình. Mặc
/// định là "C", không mở được đường dẫn có dấu. Android và iOS luôn dùng UTF-8.
void _useUtf8() {
  const lcCtype = 0;
  final setLocale = DynamicLibrary.process()
      .lookupFunction<
        Pointer<Utf8> Function(Int, Pointer<Utf8>),
        Pointer<Utf8> Function(int, Pointer<Utf8>)
      >('setlocale');
  final name = 'C.UTF-8'.toNativeUtf8();
  final result = setLocale(lcCtype, name);
  malloc.free(name);
  if (result == nullptr) throw StateError('Máy này không có locale C.UTF-8.');
}
