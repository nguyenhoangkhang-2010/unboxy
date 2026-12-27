import 'package:path/path.dart' as p;

import 'models.dart';

final _newStyle = RegExp(r'^(.*)\.part(\d+)\.rar$', caseSensitive: false);
final _oldStyle = RegExp(r'^(.*)\.(rar|[r-z]\d{2})$', caseSensitive: false);

(String, int)? _volumeOf(String path) {
  final name = p.basename(path);
  if (_newStyle.firstMatch(name) case final match?) {
    return ('${match[1]!.toLowerCase()}.part', int.parse(match[2]!));
  }
  if (_oldStyle.firstMatch(name) case final match?) {
    final extension = match[2]!.toLowerCase();
    // .rar đứng trước, sau đó .r00 … .r99, .s00 …
    final order = extension == 'rar'
        ? 0
        : (extension.codeUnitAt(0) - 0x72) * 100 +
              int.parse(extension.substring(1)) +
              1;
    return (match[1]!.toLowerCase(), order);
  }
  return null;
}

/// Tên chung của bộ RAR nhiều phần mà [name] thuộc về, null nếu không phải RAR.
/// Có dấu `|` để không trùng với tên một file thật.
String? volumeSetOf(String name) => switch (_volumeOf(name)) {
  (final set, _) => '$set|',
  null => null,
};

/// Sắp các file đã chọn theo thứ tự phần, phần đầu tiên đứng trước.
///
/// Báo lỗi nếu người dùng chọn nhiều file không thuộc cùng một bộ RAR.
List<String> orderVolumes(List<String> paths) {
  if (paths.length < 2) return paths;
  final volumes = [for (final path in paths) (path, _volumeOf(path))];
  final base = volumes.first.$2?.$1;
  if (base == null || volumes.any((v) => v.$2?.$1 != base)) {
    throw const ArchiveFailure(FailureKind.notOneSet);
  }
  volumes.sort((a, b) => a.$2!.$2.compareTo(b.$2!.$2));
  return [for (final volume in volumes) volume.$1];
}

bool isGzipName(String path) =>
    const {'.gz', '.tgz'}.contains(p.extension(path).toLowerCase());

/// Tên bộ file nén, dùng để đặt tên thư mục kết quả.
String archiveTitle(String path) {
  final name = p.basename(path);
  final title = name.replaceFirst(
    RegExp(
      r'(\.part\d+\.rar|\.tar\.gz|\.(rar|zip|7z|tar|tgz|gz|cbz|cbr|cb7))$',
      caseSensitive: false,
    ),
    '',
  );
  return title.isEmpty ? name : title;
}
