import 'dart:io';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';

import '../library_store.dart';
import '../ui/box_view.dart';
import '../ui/page_scaffold.dart';
import '../l10n.dart';
import '../ui/theme.dart';

class _Topic {
  const _Topic(
    this.icon,
    this.color,
    this.question,
    this.answer, {
    this.steps = const [],
  });

  final IconData icon;
  final Color color;
  final String question;
  final String answer;

  /// Các bước làm theo thứ tự, hiện sau [answer].
  final List<String> steps;
}

/// Câu hỏi thường gặp, chia theo việc đang làm.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  /// App được xem file trong máy và lưu kết quả vào Documents/Unboxy.
  bool get _shared => AppScope.maybeOf(context)?.archives.hasAccess ?? false;

  List<(String, List<_Topic>)> get _groups => [
    (
      tr('Opening archives', 'Mở file nén'),
      [
        _Topic(
          CupertinoIcons.square_stack_3d_up,
          Color(0xFF7443B8),
          tr(
            'How do I open a multi-part archive?',
            'Mở file nén chia nhiều phần thế nào?',
          ),
          tr(
            'Multi-part RAR sets have names like movie.part1.rar, movie.part2.rar, or movie.rar, movie.r00.',
            'Bộ RAR nhiều phần có tên như phim.part1.rar, phim.part2.rar hoặc '
                'phim.rar, phim.r00.',
          ),
          steps: [
            tr(
              'Download every part to your device.',
              'Tải đủ mọi phần về máy.',
            ),
            tr(
              'If the set is listed on Home, just tap it: the app already found every part.',
              'Bộ file đã hiện ở Trang chủ thì chỉ cần chạm vào: app đã gom '
                  'đủ các phần.',
            ),
            tr(
              'Otherwise tap "Choose archive" on Home.',
              'Nếu chưa hiện, bấm "Chọn file nén" ở Trang chủ.',
            ),
            tr(
              'Select all the parts together and open them. If one is missing, the app tells you its name.',
              'Chọn tất cả các phần cùng lúc rồi mở. Thiếu phần nào, app sẽ '
                  'báo tên phần đó.',
            ),
          ],
        ),
        _Topic(
          CupertinoIcons.checkmark_square,
          Color(0xFF0F766E),
          tr('Can I take just a few files?', 'Chỉ lấy vài file được không?'),
          tr(
            'Yes, there is no need to extract everything.',
            'Được, bạn không cần giải nén hết.',
          ),
          steps: [
            tr(
              'Open the archive to see what is inside.',
              'Mở file nén để xem danh sách bên trong.',
            ),
            tr(
              'Tap the files you want, or tap a folder row to select the whole folder.',
              'Chạm vào file cần lấy, hoặc chạm vào dòng thư mục để chọn cả '
                  'thư mục.',
            ),
            tr(
              'Tap the yellow "Extract" button. With nothing selected, the app takes everything.',
              'Bấm nút vàng "Giải nén". Không chọn gì thì app lấy tất cả.',
            ),
          ],
        ),
        if (Platform.isAndroid)
          _Topic(
            CupertinoIcons.arrow_up_right_square,
            Color(0xFF2569B3),
            tr(
              'Can I open an archive from another app?',
              'Mở file nén từ app khác được không?',
            ),
            tr(
              'Yes. Tap the file and choose Unboxy. If Android opens it with a different app, use the Share button in that app and choose Unboxy.',
              'Được. Bấm vào file rồi chọn Unboxy. Nếu Android tự mở file bằng '
                  'app khác, hãy dùng nút Chia sẻ của app đó và chọn Unboxy.',
            ),
          ),
      ],
    ),
    (
      tr('When something goes wrong', 'Khi gặp trục trặc'),
      [
        _Topic(
          CupertinoIcons.lock,
          Color(0xFFB83E70),
          tr('What if I forgot the password?', 'Quên mật khẩu thì sao?'),
          tr(
            'The app cannot recover passwords. Ask the person who sent the file, and check capitals, spaces and accents.',
            'App không tìm được mật khẩu. Hãy hỏi người gửi file, và nhớ kiểm '
                'tra chữ hoa, chữ thường, dấu cách và dấu tiếng Việt.',
          ),
        ),
        _Topic(
          CupertinoIcons.exclamationmark_triangle,
          Color(0xFFC0392B),
          tr(
            'Why does the app say a file is damaged?',
            'Vì sao app báo file bị hỏng?',
          ),
          tr(
            'Usually the download did not finish. Download it again and retry. If that fails, ask the sender to pack and send it again. Files that can still be read are extracted, and the app lists the damaged ones.',
            'Hay gặp nhất là file tải về chưa đủ. Hãy tải lại rồi thử lần nữa. '
                'Nếu vẫn lỗi, nhờ người gửi nén và gửi lại. File nào còn đọc '
                'được thì app vẫn lấy ra và báo rõ file nào hỏng.',
          ),
        ),
        _Topic(
          CupertinoIcons.archivebox,
          Color(0xFFB4500F),
          tr(
            'Why does the app say there is not enough space?',
            'Vì sao app báo thiếu dung lượng?',
          ),
          tr(
            'The device must hold both the archive and the extracted files. Archives opened with "Choose archive" or from another app are also copied while open, so a 1 GB archive may need 2 GB free or more. The copy is removed at the end.',
            'Máy phải chứa cả file nén và phần giải nén ra. File mở bằng nút '
                '"Chọn file nén" hoặc từ app khác còn được chép tạm trong lúc '
                'mở, nên file 1 GB có thể cần 2 GB trống hoặc hơn. Bản chép '
                'tạm được xóa khi xong.',
          ),
        ),
        if (Platform.isAndroid)
          _Topic(
            CupertinoIcons.moon_zzz,
            Color(0xFF3F51A3),
            tr(
              'Can I leave the app while it is extracting?',
              'Rời app khi đang giải nén có sao không?',
            ),
            tr(
              'Yes. Extraction keeps running and shows its progress in a notification. Just do not swipe the app away from recent apps, or it has to start over.',
              'Không sao. Việc giải nén vẫn chạy và có thông báo tiến độ. Chỉ '
                  'đừng vuốt bỏ app khỏi danh sách gần đây, vì khi đó phải làm '
                  'lại từ đầu.',
            ),
          ),
      ],
    ),
    (
      tr('After extracting', 'Sau khi giải nén'),
      [
        _Topic(
          CupertinoIcons.folder_open,
          const Color(0xFF8A6100),
          tr('Where are the extracted files?', 'File đã giải nén nằm ở đâu?'),
          _shared
              ? tr(
                  'On the Library page, and in the Documents/Unboxy folder of your device. Other apps can see them there, and they stay if you remove Unboxy.',
                  'Trong trang Thư viện, và trong thư mục Documents/Unboxy của '
                      'máy. App khác thấy được chúng ở đó, và gỡ Unboxy thì '
                      'chúng vẫn còn.',
                )
              : Platform.isAndroid
              ? tr(
                  'On the Library page of the app. To let other apps see them, save them to the device:',
                  'Trong trang Thư viện của app. Muốn app khác nhìn thấy thì lưu '
                      'ra máy:',
                )
              : tr(
                  'On the Library page, and in the Files app under On My iPhone. Removing the app deletes them.',
                  'Trong trang Thư viện, và trong app Tệp, mục Trên iPhone. Gỡ '
                      'app thì các file này sẽ mất.',
                ),
          steps: Platform.isAndroid && !_shared
              ? [
                  tr(
                    'Open the folder in Library.',
                    'Mở thư mục trong Thư viện.',
                  ),
                  tr(
                    'Tap "Save to device" and choose a place.',
                    'Bấm "Lưu ra máy" rồi chọn nơi lưu.',
                  ),
                  tr(
                    'Save before removing the app: anything not saved to the device is lost.',
                    'Nhớ lưu trước khi gỡ app: gì chưa lưu ra máy sẽ mất.',
                  ),
                ]
              : const [],
        ),
        _Topic(
          CupertinoIcons.trash,
          Color(0xFF5B6E6B),
          tr(
            'Does deleting in the app remove the original archive?',
            'Xóa trong app có mất file nén gốc không?',
          ),
          tr(
            'No. The app only deletes the extracted files in Library. The original archive and anything you saved to the device stay as they are.',
            'Không. App chỉ xóa phần đã giải nén nằm trong Thư viện. File nén '
                'gốc và những gì bạn đã lưu ra máy vẫn còn nguyên.',
          ),
        ),
      ],
    ),
  ];

  /// Câu đang mở; mở câu khác thì câu này đóng lại.
  String? _open;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: tr('Help', 'Hướng dẫn'),
    header: Row(
      children: [
        Expanded(
          child: Text(
            tr(
              'Tap a question to see the answer.',
              'Chạm vào câu hỏi để xem câu trả lời.',
            ),
            style: TextStyle(fontSize: 17, height: 1.4),
          ),
        ),
        SizedBox(width: 12),
        SizedBox.square(
          dimension: 104,
          child: ExcludeSemantics(child: BoxView(mood: BoxMood.unpacking)),
        ),
      ],
    ),
    slivers: [
      SliverList.list(
        children: [
          for (final (title, topics) in _groups) ...[
            GroupTitle(title),
            GroupCard(
              children: [for (final topic in topics) _row(context, topic)],
            ),
          ],
        ],
      ),
    ],
  );

  Widget _row(BuildContext context, _Topic topic) {
    final open = _open == topic.question;
    return Semantics(
      button: true,
      expanded: open,
      child: InkWell(
        onTap: () => setState(() => _open = open ? null : topic.question),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(topic.icon, topic.color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        topic.question,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: motion(context, 280),
                      curve: Curves.easeInOutCubic,
                      alignment: Alignment.topLeft,
                      child: open
                          ? _answer(context, topic)
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 40,
                child: AnimatedRotation(
                  turns: open ? 0.25 : 0,
                  duration: motion(context, 240),
                  child: const RowChevron(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _answer(BuildContext context, _Topic topic) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(topic.answer, style: const TextStyle(fontSize: 16, height: 1.5)),
        for (final (index, step) in topic.steps.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: topic.color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    textScaler: TextScaler.noScaling,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    step,
                    style: const TextStyle(fontSize: 16, height: 1.45),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}
