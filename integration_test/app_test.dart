import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unboxy/archive/archive_service.dart';
import 'package:unboxy/l10n.dart';
import 'package:unboxy/library.dart';
import 'package:unboxy/library_store.dart';
import 'package:unboxy/main.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;

/// Chạy trên máy ảo hoặc điện thoại thật: kiểm tra UnRAR (C++) được đóng gói
/// đúng và app mở lên được. Dữ liệu mẫu nằm ngay trong file vì máy không đọc
/// được thư mục test/.
const _samples = {
  'rar5.rar':
      'UmFyIRoHAQDMDaKSIQQAAAEPv1uks+uGNvleoztkSNZbHQAqaoeS2k9Gvxo4OA3Q79mR'
      '9RmR0HghFICP17JFmX8KSqWLtx6Y3AGptiHH8sxKdkGl2Mw4Tqe3J0Q7pEQrUe21nRtg'
      '71TyCNNuuRqqrJiXhDfD5PdftgAFQJ2wPgoBX7eVW0X3q3gctw6VUIfuBpvwKDH1oHgq'
      'GOb+wza7JekSov8GpQdcivQtCxC0wa/BoahQ/iFxeb+2qkoAvagpQhog8NI8xu7esa0I'
      'wbxLdKbZbbpCRo/M21Cs0AYoebH6ahpwZy7pngcOVNuoQnQsG1bDU98tcu2ywg0iE+pC'
      '5oOo0/CltipSSm/YdQIIAts0icQs/ByyPFvc37UyEA==',
  'rar4.rar':
      'UmFyIRoHAM6Zc4AADQAAAAAAAADyBUQQkDBBM86CIW1OshvD1qPytVe3c8NtFbXH1Qf5'
      'xZgU8CQ1is3v+3scJlTrwBbOmvwNI81pYoQdo+/2mxfvY+cWmKNnaVofhgdnLPytWhVt'
      'I6dkBwVVh21pVstj+whoKjH90paLhkFnFeHyUv9WokvLDba4sMjmKiwRftb8K34xmhpX'
      'mYJ48gVEEJAwQTPFe62k3AlU5IOm2aokx7oQ',
  'thuong.zip':
      'UEsDBBQAAAAIANqtmF18vim1PAAAADARAAAMAAAAeGluIGNoYW8udHh0i8jMU0jOOLwg'
      'XyEs8+Hu9hIFv8RcXq6IUdFR0VHRUdFR0VHRUdFR0VHRUdFR0VHRUdFR0VHRUdERKwoA'
      'UEsBAhQAFAAAAAgA2q2YXXy+KbU8AAAAMBEAAAwAAAAAAAAAAAAAALaBAAAAAHhpbiBj'
      'aGFvLnR4dFBLBQYAAAAAAQABADoAAABmAAAAAAA=',
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  for (final MapEntry(key: name, value: data) in _samples.entries) {
    test('giải nén $name', () async {
      final library = await Library.open();
      final work = Directory(library.workDir);
      final archive = File(p.join(work.path, name))
        ..writeAsBytesSync(base64Decode(data));
      final password = name.endsWith('.rar') ? 'secret' : null;

      if (password != null) {
        await expectLater(
          listArchive([archive.path], workDir: work.path),
          throwsA(
            isA<ArchiveFailure>().having(
              (failure) => failure.kind,
              'kind',
              FailureKind.needPassword,
            ),
          ),
        );
      }
      final staging = library.newStagingDir();
      final report = await ExtractTask.start(
        [archive.path],
        stagingDir: staging,
        password: password,
        onProgress: (_) {},
      ).result;
      expect(report.fileCount, 1);
      final folder = await library.commit(staging, 'thu $name');
      final text = File(p.join(folder.path, 'xin chao.txt')).readAsStringSync();
      expect(text, contains('Xin chào Việt Nam'));
      folder.deleteSync(recursive: true);
    });
  }

  testWidgets('mở app và xem chính sách', (tester) async {
    final data = await AppData.open();
    data.settings
      ..introSeen = true
      ..language = AppLanguage.vietnamese;
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await tester.pumpAndSettle();
    expect(find.text('Chọn file nén'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Chính sách riêng tư'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chính sách riêng tư'));
    await tester.pumpAndSettle();
    expect(find.text('Tóm tắt'), findsOneWidget);
  });
}
