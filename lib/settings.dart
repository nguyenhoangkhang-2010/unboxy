import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import 'l10n.dart';

/// Khớp với `version` trong pubspec.yaml (có test kiểm tra).
const appVersion = '1.0.0';

enum LibrarySort { newest, name, size }

/// Lựa chọn của người dùng, lưu thành một file JSON nhỏ trong vùng riêng.
class Settings extends ChangeNotifier {
  Settings(this._file) {
    try {
      final data = jsonDecode(_file.readAsStringSync()) as Map<String, Object?>;
      _themeMode =
          ThemeMode.values.asNameMap()[data['theme']] ?? ThemeMode.system;
      _sort =
          LibrarySort.values.asNameMap()[data['sort']] ?? LibrarySort.newest;
      _introSeen = data['introSeen'] == true;
      _glass = data['glass'] != false;
      _accessDeclined = data['accessDeclined'] == true;
      _language =
          AppLanguage.values.asNameMap()[data['language']] ??
          AppLanguage.system;
    } catch (_) {
      // Chưa có file, hoặc file hỏng: dùng giá trị mặc định.
    }
  }

  final File _file;

  var _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;
  set themeMode(ThemeMode value) => _update(() => _themeMode = value);

  var _sort = LibrarySort.newest;
  LibrarySort get sort => _sort;
  set sort(LibrarySort value) => _update(() => _sort = value);

  var _introSeen = false;
  bool get introSeen => _introSeen;
  set introSeen(bool value) => _update(() => _introSeen = value);

  /// Đã bấm "Để sau" ở thẻ xin quyền trên Trang chủ.
  var _accessDeclined = false;
  bool get accessDeclined => _accessDeclined;
  set accessDeclined(bool value) => _update(() => _accessDeclined = value);

  /// Hiệu ứng kính lỏng. Tắt được cho máy yếu.
  var _glass = true;
  bool get glass => _glass;
  set glass(bool value) => _update(() => _glass = value);

  var _language = AppLanguage.system;
  AppLanguage get language => _language;
  set language(AppLanguage value) => _update(() => _language = value);

  void _update(void Function() change) {
    change();
    notifyListeners();
    try {
      _file.writeAsStringSync(
        jsonEncode({
          'theme': _themeMode.name,
          'sort': _sort.name,
          'introSeen': _introSeen,
          'glass': _glass,
          'accessDeclined': _accessDeclined,
          'language': _language.name,
        }),
      );
    } on FileSystemException {
      // Không lưu được thì lựa chọn chỉ có tác dụng trong lần mở này.
    }
  }
}
