import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../library.dart';
import '../library_store.dart';
import '../settings.dart';
import '../ui/glass.dart';
import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import '../ui/theme_picker.dart';
import '../ui/widgets.dart';
import 'about_screen.dart';
import 'formats_screen.dart';
import 'help_screen.dart';
import 'intro_screen.dart';
import 'licenses_screen.dart';
import 'privacy_screen.dart';
import '../l10n.dart';
import 'storage_screen.dart';

void openPage(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final data = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([data.store, data.settings, data.archives]),
      builder: (context, _) => PageScaffold(
        title: tr('Settings', 'Cài đặt'),
        showBack: false,
        header: StorageSummary(store: data.store),
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _groups(context, data),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _groups(BuildContext context, AppData data) => [
    GroupTitle(tr('Appearance', 'Giao diện')),
    GroupCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: ThemePicker(
            value: data.settings.themeMode,
            onChanged: (mode) => data.settings.themeMode = mode,
          ),
        ),
        SettingsRow(
          icon: CupertinoIcons.globe,
          color: const Color(0xFF7443B8),
          label: tr('Language', 'Ngôn ngữ'),
          detail: languageName(data.settings.language),
          onTap: () => _pickLanguage(context, data.settings),
        ),
        SettingsRow(
          icon: CupertinoIcons.drop,
          color: const Color(0xFF2B8FB8),
          label: tr('Liquid glass effect', 'Hiệu ứng kính lỏng'),
          detail: tr('Turn off if the app feels slow', 'Tắt nếu máy chạy chậm'),
          onTap: () => data.settings.glass = !data.settings.glass,
          trailing: CupertinoSwitch(
            value: data.settings.glass,
            activeTrackColor: Theme.of(context).colorScheme.primary,
            onChanged: (value) => data.settings.glass = value,
          ),
        ),
      ],
    ),
    GroupTitle(tr('Data', 'Dữ liệu')),
    GroupCard(
      children: [
        SettingsRow(
          icon: CupertinoIcons.chart_pie,
          color: const Color(0xFF0F766E),
          label: tr('Manage storage', 'Quản lý dung lượng'),
          detail: data.store.totalSize == 0
              ? tr('Nothing in the library yet', 'Chưa có gì trong thư viện')
              : tr(
                  'Using ${formatSize(data.store.totalSize)}',
                  'Đang dùng ${formatSize(data.store.totalSize)}',
                ),
          onTap: () => openPage(context, const StorageScreen()),
        ),
        if (data.archives.supported)
          SettingsRow(
            icon: CupertinoIcons.folder,
            color: const Color(0xFF2569B3),
            label: tr('Access to files', 'Quyền xem file trong máy'),
            detail: data.archives.hasAccess ?? false
                ? tr(
                    'Allowed. Results are kept in Documents/Unboxy',
                    'Đã cho phép. Kết quả nằm trong Documents/Unboxy',
                  )
                : tr(
                    'Off. The app only sees files you choose',
                    'Chưa bật. App chỉ thấy file bạn tự chọn',
                  ),
            onTap: data.archives.hasAccess ?? false
                ? data.archives.openSettings
                : data.archives.requestAccess,
          ),
      ],
    ),
    GroupTitle(tr('Help', 'Trợ giúp')),
    GroupCard(
      children: [
        SettingsRow(
          icon: CupertinoIcons.lightbulb,
          color: const Color(0xFFB4500F),
          label: tr('Help', 'Hướng dẫn'),
          detail: tr(
            'Passwords, multi-part files, errors',
            'Mật khẩu, nhiều phần, báo lỗi',
          ),
          onTap: () => openPage(context, const HelpScreen()),
        ),
        SettingsRow(
          icon: CupertinoIcons.doc_on_doc,
          color: const Color(0xFF2569B3),
          label: tr('Supported formats', 'Định dạng mở được'),
          detail: 'RAR, ZIP, 7z, TAR, GZ',
          onTap: () => openPage(context, const FormatsScreen()),
        ),
        SettingsRow(
          icon: CupertinoIcons.play_rectangle,
          color: const Color(0xFF7443B8),
          label: tr('Show the introduction again', 'Xem lại phần giới thiệu'),
          onTap: () => showIntro(context),
        ),
      ],
    ),
    GroupTitle(tr('About', 'Về ứng dụng')),
    GroupCard(
      children: [
        SettingsRow(
          icon: CupertinoIcons.cube_box,
          color: const Color(0xFF0F766E),
          label: tr('About Unboxy', 'Giới thiệu Unboxy'),
          detail: tr('Version $appVersion', 'Phiên bản $appVersion'),
          onTap: () => openPage(context, const AboutScreen()),
        ),
        SettingsRow(
          icon: CupertinoIcons.lock_shield,
          color: const Color(0xFF3F51A3),
          label: tr('Privacy policy', 'Chính sách riêng tư'),
          detail: tr(
            'Your files never leave the device',
            'File của bạn không rời khỏi máy',
          ),
          onTap: () => openPage(context, const PrivacyScreen()),
        ),
        SettingsRow(
          icon: CupertinoIcons.doc_text,
          color: const Color(0xFF5B6E6B),
          label: tr('Software licenses', 'Giấy phép phần mềm'),
          onTap: () => openPage(context, const LicensesScreen()),
        ),
      ],
    ),
  ];
}

String languageName(AppLanguage language) => language == AppLanguage.system
    ? tr('Same as device', 'Theo máy')
    : language.ownName;

Future<void> _pickLanguage(BuildContext context, Settings settings) async {
  final picked = await showGlassSheet<AppLanguage>(
    context,
    (context) => Column(
      children: [
        for (final language in AppLanguage.values)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 26),
            minTileHeight: 56,
            title: Text(
              languageName(language),
              style: const TextStyle(fontSize: 17),
            ),
            textColor: glassForeground(context),
            trailing: Tick(language == settings.language),
            onTap: () => Navigator.pop(context, language),
          ),
        const SizedBox(height: 10),
      ],
    ),
  );
  if (picked != null) settings.language = picked;
}

/// Một dòng trong thẻ cài đặt.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.color,
    required this.label,
    this.detail,
    this.onTap,
    this.trailing = const RowChevron(),
  });

  final IconData icon;
  final Color color;
  final String label;
  final String? detail;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
    minTileHeight: 62,
    horizontalTitleGap: 16,
    leading: IconTile(icon, color),
    title: Text(
      label,
      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
    ),
    subtitle: detail == null
        ? null
        : Text(
            detail!,
            style: TextStyle(color: Palette.secondaryText(context)),
          ),
    trailing: trailing,
    onTap: onTap,
  );
}
