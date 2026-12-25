import 'dart:io';
import 'dart:math';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/box_view.dart';
import '../ui/glass.dart';
import '../ui/theme.dart';
import '../l10n.dart';
import '../ui/widgets.dart';

Future<void> showIntro(BuildContext context) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: motion(context, 350),
    reverseTransitionDuration: motion(context, 350),
    pageBuilder: (_, _, _) => const IntroScreen(),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  ),
);

/// Giới thiệu khi mở app lần đầu. Chiếc hộp đổi dáng theo từng trang.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static List<({BoxMood? mood, String title, String text})> get _pages => [
    (
      mood: BoxMood.closed,
      title: tr('Open archives on your device', 'Mở file nén ngay trên máy'),
      text: tr(
        'RAR, ZIP, 7z, TAR and GZ. No network needed, files go nowhere.',
        'RAR, ZIP, 7z, TAR và GZ. Không cần mạng, file không gửi đi đâu.',
      ),
    ),
    (
      mood: null,
      title: tr('Take only what you need', 'Chỉ lấy file bạn cần'),
      text: tr(
        'See what is inside, tick a few files and extract just those.',
        'Xem bên trong có gì, tích vài file rồi giải nén riêng chúng.',
      ),
    ),
    if (Platform.isAndroid)
      (
        mood: BoxMood.unpacking,
        title: tr('Big files keep running', 'File lớn cứ để đó chạy'),
        text: tr(
          'Switch apps or turn off the screen, extraction carries on.',
          'Sang app khác hay tắt màn hình, việc giải nén vẫn tiếp tục.',
        ),
      ),
    (
      mood: BoxMood.done,
      title: tr('Ready to use', 'Lấy ra là dùng được'),
      text: Platform.isAndroid
          ? tr(
              'View photos, open, share or save to the device.',
              'Xem ảnh, mở, chia sẻ hoặc lưu ra máy.',
            )
          : tr(
              'View photos, open, share, or find them in the Files app.',
              'Xem ảnh, mở, chia sẻ, hoặc tìm lại trong app Tệp.',
            ),
    ),
  ];

  final _controller = PageController();
  var _index = 0;

  bool get _last => _index == _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_last) {
      Navigator.pop(context);
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _controller.jumpToPage(_index + 1);
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: StageBackground(
          child: SafeArea(
            minimum: const EdgeInsets.only(bottom: 20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final box = min(
                  constraints.maxWidth * 0.62,
                  constraints.maxHeight * 0.36,
                );
                return Column(
                  children: [
                    SizedBox(
                      height: 56,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: _last
                            ? null
                            : Padding(
                                padding: const EdgeInsets.only(right: 14),
                                child: Glass(
                                  radius: 22,
                                  child: TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    style: TextButton.styleFrom(
                                      foregroundColor: glassForeground(context),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: Text(tr('Skip', 'Bỏ qua')),
                                  ),
                                ),
                              ),
                      ),
                    ),
                    SizedBox(
                      width: box,
                      height: box,
                      child: ExcludeSemantics(
                        child: AnimatedSwitcher(
                          duration: motion(context, 320),
                          child: switch (_pages[_index].mood) {
                            final mood? => BoxView(
                              key: const ValueKey('box'),
                              mood: mood,
                            ),
                            null => const _PickDemo(),
                          },
                        ),
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _controller,
                        onPageChanged: (index) =>
                            setState(() => _index = index),
                        children: [
                          for (final page in _pages)
                            SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(
                                28,
                                20,
                                28,
                                12,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    page.title,
                                    textAlign: TextAlign.center,
                                    style: text.headlineMedium!.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    page.text,
                                    textAlign: TextAlign.center,
                                    style: text.bodyLarge!.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    _dots(context),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: BigButton(
                        label: _last
                            ? tr('Start', 'Bắt đầu')
                            : tr('Continue', 'Tiếp tục'),
                        onPressed: _next,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _dots(BuildContext context) => Semantics(
    label: tr(
      'Page ${_index + 1} of ${_pages.length}',
      'Trang ${_index + 1} trong ${_pages.length}',
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < _pages.length; i++)
          AnimatedContainer(
            duration: motion(context, 240),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == _index ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == _index ? Palette.amber : Colors.white38,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}

/// Hình minh họa việc tích chọn: ba file, hai dấu tích lần lượt bật lên.
class _PickDemo extends StatelessWidget {
  const _PickDemo();

  static const _rows = [('a.jpg', true), ('b.pdf', false), ('c.mp3', true)];

  @override
  Widget build(BuildContext context) => FittedBox(
    child: Container(
      width: 250,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const ShapeDecoration(
        color: Palette.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.all(Radius.circular(30)),
        ),
      ),
      child: TweenAnimationBuilder(
        duration: motion(context, 1300),
        tween: Tween<double>(begin: 0, end: 1),
        builder: (_, value, _) => Column(
          children: [
            for (final (index, (name, picked)) in _rows.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 9,
                ),
                child: Row(
                  children: [
                    FileBadge(name),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Container(
                        height: 11,
                        margin: EdgeInsets.only(right: 20.0 + index * 14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC4DAD5),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    Icon(
                      picked && value > 0.35 + index * 0.2
                          ? CupertinoIcons.checkmark_circle_fill
                          : CupertinoIcons.circle,
                      color: picked && value > 0.35 + index * 0.2
                          ? Palette.teal
                          : const Color(0xFF9DB5B0),
                      size: 28,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
