import 'dart:io';

import 'package:flutter/services.dart';

/// Các thư mục gốc để tìm file nén, và thư mục Documents chung của máy.
typedef StoragePlaces = ({List<String> roots, String documents});

/// Bộ nhớ chung của điện thoại. Chỉ Android cho app xem file ngoài vùng riêng.
class DeviceStorage {
  const DeviceStorage();

  static const _channel = MethodChannel('unboxy/storage');

  bool get supported => Platform.isAndroid;

  Future<bool> hasAccess() async =>
      supported &&
      (await _channel.invokeMethod<bool>('hasStorageAccess') ?? false);

  /// Đưa người dùng tới nơi cho phép. Kết quả chỉ biết khi họ quay lại app.
  Future<void> requestAccess() =>
      _channel.invokeMethod<void>('requestStorageAccess');

  /// Mở trang quyền trong Cài đặt của Android, kể cả khi đã cho phép.
  Future<void> openSettings() =>
      _channel.invokeMethod<void>('openAccessSettings');

  Future<StoragePlaces> places() async {
    final data = (await _channel.invokeMapMethod<String, Object?>(
      'storagePlaces',
    ))!;
    return (
      roots: (data['roots']! as List).cast<String>(),
      documents: data['documents']! as String,
    );
  }

  /// Số byte còn trống ở nơi chứa [path]. Null nếu không biết.
  Future<int?> freeSpace(String path) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<int>('freeSpace', path);
    } on PlatformException {
      return null;
    }
  }
}
