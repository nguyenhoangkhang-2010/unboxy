import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import '../l10n.dart';
import '../ui/widgets.dart';

/// App mở được gì, chưa mở được gì.
class FormatsScreen extends StatelessWidget {
  const FormatsScreen({super.key});

  static List<(String, String, String)> get _open => [
    (
      'rar',
      'RAR',
      tr(
        'RAR4 and RAR5, passwords, multi-part (part1, r00)',
        'RAR4 và RAR5, mật khẩu, chia nhiều phần (part1, r00)',
      ),
    ),
    ('zip', 'ZIP', tr('Legacy and AES passwords', 'Mật khẩu kiểu cũ và AES')),
    (
      '7z',
      '7z',
      tr(
        'Passwords; each compressed block up to 512 MB',
        'Mật khẩu; mỗi khối nén tối đa 512 MB',
      ),
    ),
    (
      'tar',
      'TAR',
      tr(
        'Keeps the folder tree, skips links',
        'Giữ nguyên cây thư mục, bỏ qua liên kết',
      ),
    ),
    (
      'gz',
      tr('GZ and TAR.GZ', 'GZ và TAR.GZ'),
      tr('Single files and whole folders', 'Cả file đơn lẫn cả thư mục'),
    ),
  ];

  static List<(String, String, String)> get _closed => [
    (
      'zip',
      tr('Multi-part ZIP, 7z', 'ZIP, 7z nhiều phần'),
      tr('.z01, .zip.001 or .7z.001 files', 'Đuôi .z01, .zip.001 hoặc .7z.001'),
    ),
    ('xz', 'XZ, BZ2, ZST', tr('Common on Linux', 'Thường gặp trên Linux')),
    (
      '7z',
      tr('7z with rare methods', '7z nén kiểu ít gặp'),
      'BCJ2, PPMd, BZip2',
    ),
    (
      'iso',
      'ISO, DMG, CAB',
      tr('Disk images and installers', 'Ảnh đĩa và bộ cài đặt'),
    ),
  ];

  static List<(String, String, String)> get _preview => [
    (
      'jpg',
      tr('Photos', 'Ảnh'),
      tr(
        'JPG, PNG, GIF, WEBP and BMP open right in the app',
        'JPG, PNG, GIF, WEBP và BMP xem ngay trong app',
      ),
    ),
    (
      'pdf',
      tr('Other files', 'File khác'),
      tr(
        'Open with an app already on your device',
        'Mở bằng app có sẵn trên máy của bạn',
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: tr('Supported formats', 'Định dạng mở được'),
    header: Text(
      tr(
        'The app looks at the content of an archive, so a wrong or missing extension is fine.',
        'App nhận ra file nén theo nội dung, nên đổi đuôi hay thiếu đuôi '
            'vẫn mở được.',
      ),
      style: TextStyle(fontSize: 16, height: 1.4),
    ),
    slivers: [
      SliverList.list(
        children: [
          GroupTitle(tr('Supported', 'Mở được')),
          GroupCard(
            children: [
              for (final item in _open) _row(context, item, works: true),
            ],
          ),
          GroupTitle(tr('Not supported yet', 'Chưa mở được')),
          GroupCard(
            children: [
              for (final item in _closed) _row(context, item, works: false),
            ],
          ),
          GroupTitle(
            tr('Viewing files after extraction', 'Xem file sau khi giải nén'),
          ),
          GroupCard(
            children: [for (final item in _preview) _row(context, item)],
          ),
        ],
      ),
    ],
  );

  Widget _row(
    BuildContext context,
    (String, String, String) item, {
    bool? works,
  }) {
    final (extension, name, detail) = item;
    return ListTile(
      contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      horizontalTitleGap: 16,
      leading: Opacity(
        opacity: works == false ? 0.5 : 1,
        child: FileBadge('x.$extension'),
      ),
      title: Text(
        name,
        style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        detail,
        style: TextStyle(color: Palette.secondaryText(context)),
      ),
      trailing: switch (works) {
        null => null,
        true => Icon(
          CupertinoIcons.checkmark_circle_fill,
          color: Theme.of(context).colorScheme.primary,
          semanticLabel: tr('Supported', 'Mở được'),
        ),
        false => Icon(
          CupertinoIcons.minus_circle,
          color: Theme.of(context).colorScheme.outline,
          semanticLabel: tr('Not supported yet', 'Chưa mở được'),
        ),
      },
    );
  }
}
