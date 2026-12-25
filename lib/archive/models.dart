/// Kiểu dữ liệu chung, gửi được qua lại giữa các isolate.
library;

import '../l10n.dart';

enum FailureKind {
  needPassword,
  wrongPassword,
  missingVolume,
  notOneSet,
  unsupported,
  corrupt,
  tooLarge,
  noSpace,
  cancelled,
  other,
}

class ArchiveFailure implements Exception {
  const ArchiveFailure(this.kind, [this.detail = '']);

  final FailureKind kind;
  final String detail;

  /// Câu thông báo hiển thị cho người dùng.
  String get message => switch (kind) {
    FailureKind.needPassword => tr(
      'This archive has a password.',
      'File nén này có mật khẩu.',
    ),
    FailureKind.wrongPassword => tr('Wrong password.', 'Mật khẩu không đúng.'),
    FailureKind.missingVolume => tr(
      'Part "$detail" is missing. Choose every part of the archive at the same time.',
      'Thiếu phần "$detail". Hãy chọn cùng lúc tất cả các phần của bộ file nén.',
    ),
    FailureKind.notOneSet => tr(
      'Pick several files only when they are parts of the same RAR set.',
      'Chỉ chọn nhiều file khi chúng là các phần của cùng một bộ RAR.',
    ),
    FailureKind.unsupported => tr(
      'This file format or compression method is not supported yet.',
      'Chưa hỗ trợ định dạng hoặc kiểu nén của file này.',
    ),
    FailureKind.corrupt => tr(
      'The archive is damaged or was not fully downloaded.',
      'File nén bị hỏng hoặc tải về chưa đủ.',
    ),
    FailureKind.tooLarge => tr(
      'This archive needs more memory than allowed.',
      'File nén này cần nhiều bộ nhớ hơn mức cho phép.',
    ),
    FailureKind.noSpace => tr(
      'There is not enough free space on the device.',
      'Máy không còn đủ dung lượng trống.',
    ),
    FailureKind.cancelled => tr('Extraction cancelled.', 'Đã hủy giải nén.'),
    FailureKind.other => tr(
      'Could not process the archive. $detail',
      'Không xử lý được file nén. $detail',
    ).trim(),
  };

  @override
  String toString() => 'ArchiveFailure(${kind.name}, $detail)';
}

class ArchiveItem {
  const ArchiveItem({
    required this.index,
    required this.path,
    required this.size,
    required this.isDirectory,
    required this.isEncrypted,
  });

  /// Thứ tự trong file nén, dùng để chỉ định mục cần lấy. Tên có thể trùng.
  final int index;
  final String path;
  final int size;
  final bool isDirectory;
  final bool isEncrypted;
}

class ArchiveListing {
  ArchiveListing(this.items);

  final List<ArchiveItem> items;

  late final List<ArchiveItem> files = [
    for (final item in items)
      if (!item.isDirectory) item,
  ];
  late final int totalSize = files.fold(0, (sum, item) => sum + item.size);
  late final bool isEncrypted = items.any((item) => item.isEncrypted);
}

class FailedItem {
  const FailedItem(this.path, this.kind);

  final String path;
  final FailureKind kind;
}

class ExtractReport {
  const ExtractReport({
    required this.fileCount,
    required this.failed,
    required this.skippedLinks,
  });

  final int fileCount;
  final List<FailedItem> failed;

  /// Liên kết (symlink) bị bỏ qua vì có thể trỏ ra ngoài thư mục đích.
  final int skippedLinks;
}

class ExtractProgress {
  const ExtractProgress(this.bytesDone, this.currentPath);

  final int bytesDone;
  final String currentPath;
}
