import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../settings.dart';
import '../ui/box_view.dart';
import '../ui/page_scaffold.dart';
import '../l10n.dart';
import 'settings_screen.dart';

/// Giới thiệu app. Chạm vào hộp để mở và đóng nắp.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  var _open = false;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: appName,
    header: Column(
      children: [
        Semantics(
          button: true,
          label: tr('The box', 'Chiếc hộp'),
          child: GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _open = !_open);
            },
            child: SizedBox.square(
              dimension: 190,
              child: BoxView(mood: _open ? BoxMood.unpacking : BoxMood.closed),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Version $appVersion', 'Phiên bản $appVersion'),
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ],
    ),
    slivers: [
      SliverList.list(
        children: [
          GroupTitle(tr('What\'s in this version', 'Có gì trong bản này')),
          GroupCard(
            children: [
              SettingsRow(
                icon: CupertinoIcons.cube_box,
                color: Color(0xFF0F766E),
                label: tr(
                  'Opens RAR, ZIP, 7z, TAR and GZ',
                  'Mở RAR, ZIP, 7z, TAR và GZ',
                ),
                detail: tr(
                  'Including password-protected files and multi-part RAR',
                  'Kể cả file có mật khẩu và RAR nhiều phần',
                ),
                trailing: null,
              ),
              SettingsRow(
                icon: CupertinoIcons.checkmark_square,
                color: Color(0xFF2569B3),
                label: tr(
                  'Take only the files you need',
                  'Chỉ lấy file bạn cần',
                ),
                detail: tr(
                  'Tick single files or a whole folder',
                  'Tích từng file hoặc cả thư mục',
                ),
                trailing: null,
              ),
              SettingsRow(
                icon: CupertinoIcons.moon_zzz,
                color: Color(0xFF3F51A3),
                label: tr(
                  'Keeps going with the screen off',
                  'Chạy tiếp khi tắt màn hình',
                ),
                detail: tr(
                  'Shows progress and tells you when it is done',
                  'Có thông báo tiến độ và khi xong',
                ),
                trailing: null,
              ),
              SettingsRow(
                icon: CupertinoIcons.photo_on_rectangle,
                color: Color(0xFFB83E70),
                label: tr(
                  'View photos right in the app',
                  'Xem ảnh ngay trong app',
                ),
                detail: tr(
                  'Swipe for the next photo, double-tap to zoom',
                  'Vuốt để sang ảnh khác, chạm hai lần để phóng to',
                ),
                trailing: null,
              ),
              SettingsRow(
                icon: CupertinoIcons.search,
                color: Color(0xFF8A6100),
                label: tr(
                  'A library that is easy to search',
                  'Thư viện dễ tìm',
                ),
                detail: tr(
                  'Accents are optional when you search',
                  'Gõ không dấu vẫn ra',
                ),
                trailing: null,
              ),
            ],
          ),
          GroupTitle(tr('Principles', 'Nguyên tắc')),
          GroupCard(
            children: [
              SettingsRow(
                icon: CupertinoIcons.wifi_slash,
                color: Color(0xFF5B6E6B),
                label: tr('No Internet', 'Không dùng Internet'),
                detail: tr(
                  'The app never asks for network access, files stay on your device',
                  'App không xin quyền mạng, file ở lại trên máy',
                ),
                trailing: null,
              ),
              SettingsRow(
                icon: CupertinoIcons.hand_raised,
                color: Color(0xFFB4500F),
                label: tr(
                  'No ads, no tracking',
                  'Không quảng cáo, không theo dõi',
                ),
                trailing: null,
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
