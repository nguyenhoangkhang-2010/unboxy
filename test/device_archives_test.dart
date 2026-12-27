import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:unboxy/archive/risk.dart';
import 'package:unboxy/device_archives.dart';
import 'package:unboxy/device_storage.dart';
import 'package:unboxy/l10n.dart';
import 'package:unboxy/library.dart';
import 'package:unboxy/library_store.dart';
import 'package:unboxy/main.dart';
import 'package:unboxy/screens/archive_screen.dart';
import 'package:unboxy/screens/home_screen.dart';
import 'package:unboxy/settings.dart';
import 'package:unboxy/ui/theme.dart';

/// Bộ nhớ điện thoại giả, là một thư mục tạm trên máy tính.
class _Phone extends DeviceStorage {
  _Phone(this.root);

  final String root;
  var access = false;
  var requests = 0;
  int? free;

  @override
  bool get supported => true;
  @override
  Future<bool> hasAccess() async => access;
  @override
  Future<void> requestAccess() async => requests++;
  @override
  Future<StoragePlaces> places() async =>
      (roots: [root], documents: p.join(root, 'Documents'));
  @override
  Future<int?> freeSpace(String path) async => free;
}

void main() {
  late Directory temp;
  late _Phone phone;
  late Library library;

  setUp(() {
    setLanguage(AppLanguage.vietnamese);
    temp = Directory.systemTemp.createTempSync('unboxy_device');
    phone = _Phone(p.join(temp.path, 'sdcard'));
    Directory(phone.root).createSync();
    library = Library(
      Directory(p.join(temp.path, 'app'))..createSync(),
      Directory(p.join(temp.path, 'work'))..createSync(),
      device: phone,
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  File put(String path, {String content = 'x', int day = 1}) =>
      File(p.join(phone.root, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content)
        ..setLastModifiedSync(DateTime(2026, 1, day));

  File putArchive(String fixture, String path) {
    final target = File(p.join(phone.root, path))..createSync(recursive: true);
    return File(p.join('test', 'fixtures', fixture)).copySync(target.path);
  }

  File get(String path) => File(p.join(phone.root, path));

  group('tìm file nén', () {
    List<List<String>> find({List<String> skip = const []}) => [
      for (final archive in findArchives([phone.root], skip: skip))
        [
          for (final path in archive.paths)
            p.relative(path, from: phone.root).replaceAll(r'\', '/'),
        ],
    ];

    test('mới nhất trước, bỏ vùng riêng, thư mục ẩn và file rỗng', () {
      put('Download/cũ.zip', day: 1);
      put('Zalo/sâu/hơn/MỚI.RAR', day: 3);
      put('Download/giữa.tar.gz', day: 2);
      put('Download/ảnh.jpg');
      put('Download/rỗng.zip', content: '');
      put('Android/data/com.game/a.zip');
      put('Android/obb/com.game/b.zip');
      put('Android/media/com.zalo/c.7z', day: 4);
      put('.ẩn/d.zip');
      put('Documents/Unboxy/kết quả/e.zip');
      expect(find(skip: [p.join(phone.root, 'Documents', 'Unboxy')]), [
        ['Android/media/com.zalo/c.7z'],
        ['Zalo/sâu/hơn/MỚI.RAR'],
        ['Download/giữa.tar.gz'],
        ['Download/cũ.zip'],
      ]);
    });

    test('gom bộ nhiều phần, đúng thứ tự, chỉ trong cùng thư mục', () {
      for (final n in [10, 2, 1]) {
        put('a/phim.part$n.rar', day: 5);
      }
      put('b/phim.part1.rar', day: 4);
      put('a/nhạc.r01', day: 3);
      put('a/nhạc.rar', day: 3);
      put('a/nhạc.r00', day: 3);
      put('a/nhạc.zip', day: 2);
      put('a/lẻ.s01', day: 1);
      expect(find(), [
        ['a/phim.part1.rar', 'a/phim.part2.rar', 'a/phim.part10.rar'],
        ['b/phim.part1.rar'],
        ['a/nhạc.rar', 'a/nhạc.r00', 'a/nhạc.r01'],
        ['a/nhạc.zip'],
      ]);
    });

    test('thư mục gốc không đọc được thì coi như trống', () {
      expect(findArchives([p.join(temp.path, 'thẻ nhớ đã tháo')]), isEmpty);
    });
  });

  group('chuyển thư viện sang Documents', () {
    test('kết quả cũ được chuyển, trùng tên thì đánh số', () async {
      File(p.join(library.root.path, 'Ảnh', 'con', 'a.txt'))
        ..createSync(recursive: true)
        ..writeAsStringSync('mới');
      get('Documents/Unboxy/Ảnh/a.txt').createSync(recursive: true);
      get('Documents/Unboxy/.extracting/dở/x').createSync(recursive: true);

      expect(await library.useDocuments(), true);
      expect(await library.useDocuments(), false);
      expect(library.roots, hasLength(2));
      var moved = 0;
      await library.migrate(onMoved: () async => moved++);
      expect(moved, 1);
      expect(
        get('Documents/Unboxy/Ảnh (2)/con/a.txt').readAsStringSync(),
        'mới',
      );
      expect(library.privateRoot.listSync(), isEmpty);
      expect(Directory(library.workDir).listSync(), isEmpty);

      // Thư mục tạm không lẫn vào danh sách.
      final store = LibraryStore(library);
      await store.reload();
      expect(store.entries!.map((e) => e.name), {'Ảnh', 'Ảnh (2)'});
    });

    test('không tạo được thư mục thì vẫn dùng chỗ cũ', () async {
      put('Documents'); // Một file đứng chắn chỗ.
      expect(await library.useDocuments(), false);
      expect(library.root.path, library.privateRoot.path);
    });
  });

  test('file có thể chạy, giả dạng đứng trước', () {
    expect(riskyFiles(['a/game.APK', 'ảnh.jpg', 'x.txt', 'hóa đơn.pdf .exe']), [
      'hóa đơn.pdf .exe',
      'a/game.APK',
    ]);
    expect(riskyFiles(['báo cáo.exe.txt', 'exe', 'www.a.com']), isEmpty);
  });

  Future<void> run(WidgetTester tester, [int frames = 25]) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().length != 1; i++) {
      await run(tester, 1);
    }
    expect(finder, findsOneWidget);
  }

  void screen(WidgetTester tester, Size size, [double scale = 1]) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  File marks() => File(p.join(temp.path, 'extracted.json'));
  AppData open() {
    final store = LibraryStore(library);
    return AppData(
      store: store,
      settings: Settings(File(p.join(temp.path, 'settings.json')))
        ..introSeen = true
        ..language = isVietnamese
            ? AppLanguage.vietnamese
            : AppLanguage.english,
      archives: DeviceArchives(store, marks()),
    );
  }

  testWidgets('xin quyền, thấy file, giải nén, dấu còn sau khi đổi tên', (
    tester,
  ) async {
    screen(tester, const Size(393, 1400));
    final original = putArchive('rar5.rar', 'Download/Tài liệu.rar');
    final before = original.readAsBytesSync();
    putArchive('basic.zip', 'Zalo/nhóm lớp.zip');
    late AppData data;
    await tester.runAsync(() async => data = open());
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await until(tester, find.text('Cho phép'));
    expect(find.text('Chọn file nén'), findsOneWidget);
    await tester.tap(find.text('Cho phép'));
    expect(phone.requests, 1);

    // Người dùng bật quyền rồi quay lại app.
    phone.access = true;
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await until(tester, find.text('Tài liệu.rar'));
    expect(find.text('Cho phép'), findsNothing);
    expect(find.text('nhóm lớp.zip'), findsOneWidget);
    expect(find.text('2 file nén'), findsOneWidget);

    await tester.tap(find.text('Tài liệu.rar'));
    await until(tester, find.text('Giải nén tất cả'));
    await run(tester);
    await tester.tap(find.text('Giải nén tất cả'));
    await until(tester, find.text('Xong'));
    await run(tester, 60);
    final result = get('Documents/Unboxy/Tài liệu/chào.txt');
    expect(result.existsSync(), true);
    expect(original.readAsBytesSync(), before);
    await tester.binding.handlePopRoute();
    await until(tester, find.textContaining('Đã giải nén, '));
    // Bản nằm trong Documents/Unboxy không bị coi là file nén mới.
    expect(data.archives.items, hasLength(2));

    await run(tester);
    await tester.longPress(find.text('Tài liệu').hitTestable());
    await run(tester);
    await tester.tap(find.text('Đổi tên'));
    await run(tester);
    await tester.enterText(find.byType(TextField).last, 'Bài tập');
    await tester.tap(find.byType(FilledButton).last);
    await run(tester); // Chờ bảng nhập đóng: ô nhập cũng chứa tên mới.
    await until(tester, find.text('Bài tập').hitTestable());
    expect(find.textContaining('Đã giải nén, '), findsOneWidget);

    // Mở lại app: dấu còn. Xóa kết quả: dấu mất.
    await tester.pumpWidget(const SizedBox());
    final archive = data.archives.items!.firstWhere(
      (archive) => archive.name == 'Tài liệu.rar',
    );
    final again = DeviceArchives(LibraryStore(library), marks());
    expect(p.basename(again.extracted(archive)!.path), 'Bài tập');
    again.extracted(archive)!.deleteSync(recursive: true);
    expect(again.extracted(archive), isNull);
    await run(tester);
    again.dispose();
    data.archives.dispose();
  });

  testWidgets('lấy vài file thì chưa đánh dấu là đã giải nén', (tester) async {
    screen(tester, const Size(393, 1000));
    phone.access = true;
    putArchive('rar5.rar', 'Download/a.rar');
    late AppData data;
    await tester.runAsync(() async => data = open());
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await until(tester, find.text('a.rar'));
    await tester.tap(find.text('a.rar'));
    await until(tester, find.text('chào.txt'));
    await run(tester);
    await tester.tap(find.text('chào.txt'));
    await run(tester);
    await tester.tap(find.text('Giải nén 1 file'));
    await until(tester, find.text('Xong'));
    await run(tester, 60);
    await tester.binding.handlePopRoute();
    await until(tester, find.text('Vừa giải nén'));
    expect(find.textContaining('Đã giải nén, '), findsNothing);
    data.archives.dispose();
  });

  testWidgets('Để sau: thẻ ẩn hẳn, vẫn bật được trong Cài đặt', (tester) async {
    screen(tester, const Size(393, 1800));
    late AppData data;
    await tester.runAsync(() async => data = open());
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await until(tester, find.text('Để sau'));
    await tester.tap(find.text('Để sau'));
    await run(tester);
    expect(find.text('Cho phép'), findsNothing);
    expect(find.text('Mở file nén đầu tiên'), findsOneWidget);
    expect(
      Settings(File(p.join(temp.path, 'settings.json'))).accessDeclined,
      true,
    );
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await run(tester);
    await tester.tap(find.text('Quyền xem file trong máy'));
    expect(phone.requests, 1);
    data.archives.dispose();
  });

  testWidgets('nhiều file: xem tất cả và tìm; tiếng Anh, chữ to, máy nhỏ', (
    tester,
  ) async {
    setLanguage(AppLanguage.english);
    phone.access = true;
    for (var i = 1; i <= 9; i++) {
      put('Download/File $i.zip', day: i);
    }
    put('Zalo/Photos.part1.rar', day: 20);
    put('Zalo/Photos.part2.rar', day: 20);
    for (final (size, scale) in const [
      (Size(320, 568), 2.0),
      (Size(393, 851), 1.0),
    ]) {
      screen(tester, size, scale);
      late AppData data;
      await tester.runAsync(() async => data = open());
      await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
      await until(tester, find.text('10 archives'));
      final list = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(HomeScreen),
              matching: find.byType(Scrollable),
            )
            .last,
      );
      final seeAll = find.text('See all 10 archives').hitTestable();
      while (seeAll.evaluate().isEmpty && list.position.extentAfter > 0) {
        list.position.jumpTo(list.position.pixels + 50);
        await tester.pump();
      }
      await run(tester);
      await tester.tap(find.text('See all 10 archives'));
      await run(tester);
      await tester.enterText(find.byType(SearchBar).last, 'zalo');
      await run(tester);
      expect(find.text('Photos.part1.rar'), findsOneWidget);
      expect(find.textContaining('2 parts'), findsOneWidget);
      expect(find.text('File 9.zip'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      data.archives.dispose();
    }
  });

  testWidgets('thẻ xin quyền vừa trên máy nhỏ, chữ to', (tester) async {
    setLanguage(AppLanguage.english);
    screen(tester, const Size(320, 568), 2);
    late AppData data;
    await tester.runAsync(() async => data = open());
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await until(tester, find.text('Allow access'));
    data.archives.dispose();
  });

  testWidgets('cảnh báo sắp hết chỗ và file chạy được', (tester) async {
    screen(tester, const Size(393, 851));
    phone.free = 10;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: ArchiveScreen(
          library: library,
          paths: [p.join('test', 'fixtures', 'chuong_trinh.zip')],
        ),
      ),
    );
    await until(tester, find.textContaining('ảnh.jpg.exe và 1 file khác'));
    await tester.tap(find.text('Giải nén tất cả'));
    await until(tester, find.text('Sắp hết chỗ trống'));
    await run(tester);
    await tester.tap(find.text('Hủy'));
    await run(tester);
    expect(library.root.listSync(), isEmpty);
    await tester.tap(find.text('Giải nén tất cả'));
    await until(tester, find.text('Sắp hết chỗ trống'));
    await run(tester);
    await tester.tap(find.text('Vẫn thử'));
    await until(tester, find.text('Xong'));
    await run(tester, 60);
    expect(library.root.listSync(), hasLength(1));
  });
}
