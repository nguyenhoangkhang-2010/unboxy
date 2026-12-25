import 'dart:ui';

import 'package:path/path.dart' as p;

import '../l10n.dart';

/// Nhóm file, dùng để tô màu và thống kê dung lượng.
enum FileKind {
  image('Photos', 'Ảnh', Color(0xFF2569B3), Color(0xFFFFD166)),
  video('Video', 'Video', Color(0xFF7443B8), Color(0xFFFF9EB1)),
  audio('Audio', 'Âm thanh', Color(0xFFB83E70), Color(0xFFCDB4FF)),
  document('Documents', 'Tài liệu', Color(0xFFB4500F), Color(0xFFFFFFFF)),
  other('Other', 'Khác', Color(0xFF5B6E6B), Color(0xFF6FC3B3));

  const FileKind(this._english, this._vietnamese, this.color, this.onTeal);

  final String _english;
  final String _vietnamese;

  String get label => tr(_english, _vietnamese);

  /// Màu trên nền trang.
  final Color color;

  /// Màu trên nền xanh ngọc, đủ sáng để nổi lên.
  final Color onTeal;

  static FileKind of(String path) => switch (p.extension(path).toLowerCase()) {
    '.jpg' ||
    '.jpeg' ||
    '.png' ||
    '.gif' ||
    '.webp' ||
    '.bmp' ||
    '.heic' ||
    '.svg' => image,
    '.mp4' || '.mkv' || '.mov' || '.avi' || '.webm' => video,
    '.mp3' || '.m4a' || '.flac' || '.wav' || '.ogg' => audio,
    '.pdf' ||
    '.doc' ||
    '.docx' ||
    '.xls' ||
    '.xlsx' ||
    '.csv' ||
    '.ppt' ||
    '.pptx' ||
    '.txt' ||
    '.md' => document,
    _ => other,
  };
}
