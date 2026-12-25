import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/page_scaffold.dart';
import '../l10n.dart';
import '../ui/theme.dart';

/// Chính sách riêng tư. Google Play yêu cầu xem được ngay trong app.
///
/// Trang web chính sách sinh từ cùng văn bản này bằng tool/make_privacy_page.py.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  static List<(IconData, String, Color)> get _facts => [
    (
      CupertinoIcons.wifi_slash,
      tr('No Internet', 'Không dùng Internet'),
      Color(0xFF2569B3),
    ),
    (
      CupertinoIcons.eye_slash,
      tr('No tracking', 'Không theo dõi'),
      Color(0xFF7443B8),
    ),
    (CupertinoIcons.nosign, tr('No ads', 'Không quảng cáo'), Color(0xFFB4500F)),
    (
      CupertinoIcons.person_crop_circle_badge_xmark,
      tr('No account needed', 'Không cần tài khoản'),
      Color(0xFF0F766E),
    ),
  ];

  /// Theo thứ tự các mục trong văn bản, giống nhau ở mọi ngôn ngữ.
  static const _icons = [
    (CupertinoIcons.text_alignleft, Color(0xFF0F766E)),
    (CupertinoIcons.doc, Color(0xFF2569B3)),
    (CupertinoIcons.folder, Color(0xFF8A6100)),
    (CupertinoIcons.lock, Color(0xFFB83E70)),
    (CupertinoIcons.bell, Color(0xFFB4500F)),
    (CupertinoIcons.trash, Color(0xFFC0392B)),
    (CupertinoIcons.arrow_2_circlepath, Color(0xFF5B6E6B)),
    (CupertinoIcons.envelope, Color(0xFF3F51A3)),
  ];

  final _text = rootBundle.loadString(
    'assets/privacy_${isVietnamese ? 'vi' : 'en'}.txt',
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _text,
    builder: (context, snapshot) {
      final (intro, sections) = _parse(snapshot.data ?? '');
      return PageScaffold(
        title: tr('Privacy policy', 'Chính sách riêng tư'),
        header: Text(
          tr(
            'Your files never leave the device.',
            'File của bạn không rời khỏi máy.',
          ),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        slivers: [
          SliverList.list(
            children: [
              const SizedBox(height: 18),
              _factGrid(context),
              for (final (index, (title, paragraphs)) in sections.indexed)
                _section(context, _icons[index], title, paragraphs),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 18, 32, 0),
                child: Text(
                  intro,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Palette.secondaryText(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );

  /// Tách văn bản thành dòng mở đầu và các mục `## `.
  static (String, List<(String, List<String>)>) _parse(String text) {
    var intro = '';
    final sections = <(String, List<String>)>[];
    for (final block in text.trim().split(RegExp(r'\r?\n\r?\n'))) {
      if (block.startsWith('## ')) {
        sections.add((block.substring(3), []));
      } else if (sections.isNotEmpty) {
        sections.last.$2.add(block);
      } else if (!block.startsWith('# ')) {
        intro = block;
      }
    }
    return (intro, sections);
  }

  Widget _factGrid(BuildContext context) => Padding(
    padding: groupMargin,
    child: LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final (icon, label, color) in _facts)
            Container(
              width: (box.maxWidth - 12) / 2,
              padding: const EdgeInsets.all(16),
              decoration: groupDecoration(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconTile(icon, color),
                  const SizedBox(height: 12),
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );

  Widget _section(
    BuildContext context,
    (IconData, Color) badge,
    String title,
    List<String> paragraphs,
  ) {
    final (icon, color) = badge;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GroupCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconTile(icon, color),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium!.copyWith(fontSize: 18),
                        ),
                      ),
                    ),
                  ],
                ),
                for (final paragraph in paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      paragraph,
                      style: const TextStyle(fontSize: 16, height: 1.5),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
