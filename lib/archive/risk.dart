import 'package:path/path.dart' as p;

const _programs = {
  '.apk', '.apks', '.xapk', '.exe', '.msi', '.bat', '.cmd', '.scr', '.pif', //
  '.vbs', '.vbe', '.wsf', '.hta', '.ps1', '.lnk', '.jar',
};

/// Các file có thể chạy hoặc cài chương trình, xét theo đuôi. File giả dạng
/// như `ảnh.jpg.exe` đứng trước.
List<String> riskyFiles(Iterable<String> paths) {
  bool isProgram(String path) =>
      _programs.contains(p.extension(path.trim()).toLowerCase());
  bool isDisguised(String path) => RegExp(
    r'\.(jpe?g|png|gif|pdf|docx?|xlsx?|txt|mp[34])\s*\.\w+$',
    caseSensitive: false,
  ).hasMatch(path.trim());
  final found = paths.where(isProgram).toList();
  return [
    ...found.where(isDisguised),
    ...found.where((path) => !isDisguised(path)),
  ];
}
