import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unboxy/l10n.dart';
import 'package:unboxy/library.dart';
import 'package:unboxy/library_store.dart';
import 'package:unboxy/main.dart';
import 'package:unboxy/screens/archive_screen.dart';
import 'package:unboxy/screens/image_screen.dart';
import 'package:unboxy/screens/item_list.dart';
import 'package:unboxy/screens/library_screen.dart';
import 'package:unboxy/settings.dart';
import 'package:unboxy/ui/theme.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late Library library;
  setUp(() {
    setLanguage(AppLanguage.vietnamese);
    temp = Directory.systemTemp.createTempSync('unboxy_ui');
    library = Library(
      Directory(p.join(temp.path, 'root'))..createSync(),
      Directory(p.join(temp.path, 'work'))..createSync(),
    );
  });
  tearDown(() => temp.deleteSync(recursive: true));

  /// Cho isolate và ổ đĩa chạy thật, xen kẽ với việc vẽ khung hình.
  Future<void> until(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200 && finder.evaluate().length != 1; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsOneWidget);
  }

  /// App thật, với các mục có sẵn trong thư viện.
  AppData appData({
    Map<String, int> items = const {},
    bool introSeen = true,
    AppLanguage language = AppLanguage.vietnamese,
  }) {
    for (final MapEntry(key: name, value: size) in items.entries) {
      File(p.join(library.root.path, name, 'a.bin'))
        ..createSync(recursive: true)
        ..writeAsBytesSync(List.filled(size, 0));
    }
    final settings = Settings(File(p.join(temp.path, 'settings.json')))
      ..introSeen = introSeen
      ..language = language;
    return AppData(store: LibraryStore(library), settings: settings);
  }

  Widget archive(String name) => MaterialApp(
    theme: buildTheme(Brightness.light),
    home: ArchiveScreen(
      library: library,
      paths: [p.join('test', 'fixtures', name)],
    ),
  );

  // Khung quá chật hoặc chữ quá to thì Flutter báo lỗi tràn, làm test hỏng.
  for (final (size, scale) in const [
    (Size(393, 851), 1.0),
    (Size(320, 480), 1.0),
    (Size(320, 568), 2.0),
    (Size(800, 360), 1.0),
    (Size(1024, 1366), 1.0),
  ]) {
    testWidgets('không tràn ở $size, chữ x$scale', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      // Giới thiệu, rồi ba trang khi chưa có gì.
      await tester.pumpWidget(
        UnboxyApp(data: Future.value(appData(introSeen: false))),
      );
      await until(tester, find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      while (find.text('Tiếp tục').evaluate().isNotEmpty) {
        await tester.tap(find.text('Tiếp tục'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('Bắt đầu'));
      await until(tester, find.text('Chọn file nén'));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byKey(const ValueKey('tab-1')));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có gì ở đây'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('tab-2')));
      await tester.pumpAndSettle();
      expect(find.text('Giao diện'), findsOneWidget);

      await tester.pumpWidget(archive('rar5.rar'));
      await until(tester, find.text('Giải nén tất cả'));
      await tester.tap(find.text('Giải nén tất cả'));
      await until(tester, find.text('Xong'));
      await tester.pump(const Duration(milliseconds: 1200));
      await until(tester, find.text('chào.txt'));
      await tester.pumpAndSettle();
      expect(Directory(p.join(library.root.path, 'rar5')).existsSync(), true);
    });
  }

  testWidgets('mật khẩu sai rồi đúng', (tester) async {
    await tester.pumpWidget(archive('rar5_hp.rar'));
    for (final password in ['sai', 'secret']) {
      await until(tester, find.byType(TextField));
      await tester.pump(const Duration(seconds: 1));
      await tester.enterText(find.byType(TextField), password);
      await tester.pump();
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump(const Duration(seconds: 1));
      if (password == 'sai') {
        await until(tester, find.textContaining('không đúng'));
      }
    }
    await until(tester, find.text('Giải nén tất cả'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('tích chọn file, cả thư mục và tất cả', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 851)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(archive('rar5.rar'));
    await until(tester, find.text('Giải nén tất cả'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chọn tất cả'));
    await tester.pumpAndSettle();
    expect(find.text('Giải nén 3 file'), findsOneWidget);
    await tester.tap(find.text('Bỏ chọn'));
    await tester.pumpAndSettle();
    expect(find.text('Giải nén tất cả'), findsOneWidget);

    await tester.tap(find.text('chào.txt'));
    await tester.pumpAndSettle();
    expect(find.text('Giải nén 1 file'), findsOneWidget);
    await tester.ensureVisible(find.text('thư mục'));
    await tester.tap(find.text('thư mục'));
    await tester.pumpAndSettle();
    expect(find.text('Giải nén 2 file'), findsOneWidget);
    await tester.tap(find.text('chào.txt'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Giải nén 1 file'));
    await until(tester, find.text('Đã lấy ra 1 file'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    final result = Directory(p.join(library.root.path, 'rar5'));
    expect(
      [
        for (final file in result.listSync(recursive: true).whereType<File>())
          p.basename(file.path),
      ],
      ['số liệu.bin'],
    );
  });

  testWidgets('tắt hiệu ứng trong máy vẫn dùng được', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(archive('basic.zip'));
    await until(tester, find.text('Giải nén tất cả'));
    await tester.tap(find.text('Giải nén tất cả'));
    await until(tester, find.text('Xong'));
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();
    expect(find.text('Xong'), findsNothing);
    await until(tester, find.text('chào.txt'));
  });

  testWidgets('thư viện: tìm, sắp xếp, đổi tên, xóa', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 851)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = appData(items: {'Ảnh Đà Lạt': 10, 'Bảng điểm': 5000});
    await tester.pumpWidget(UnboxyApp(data: Future.value(data)));
    await until(tester, find.text('Gần đây'));
    await tester.tap(find.byKey(const ValueKey('tab-1')));
    await tester.pumpAndSettle();
    final page = find.byType(LibraryScreen);
    Finder row(String name) =>
        find.descendant(of: page, matching: find.text(name));

    await tester.enterText(find.byType(SearchBar), 'da lat');
    await tester.pumpAndSettle();
    expect(row('Ảnh Đà Lạt'), findsOneWidget);
    expect(row('Bảng điểm'), findsNothing);
    await tester.enterText(find.byType(SearchBar), '');
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sắp xếp'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dung lượng lớn nhất'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(row('Bảng điểm')).dy,
      lessThan(tester.getTopLeft(row('Ảnh Đà Lạt')).dy),
    );
    // Lựa chọn còn nguyên ở lần mở sau.
    final reopened = Settings(File(p.join(temp.path, 'settings.json')));
    expect(reopened.sort, LibrarySort.size);

    await tester.longPress(row('Bảng điểm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Bảng điểm');
    await tester.enterText(field, 'Ảnh Đà Lạt');
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(find.text('Đã có mục tên này.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Điểm thi');
    await tester.tap(find.byType(FilledButton).last);
    await until(tester, row('Điểm thi'));
    await tester.pumpAndSettle();

    await tester.longPress(row('Điểm thi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    for (var i = 0; i < 40 && data.store.entries!.length > 1; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(row('Điểm thi'), findsNothing);
    expect(library.root.listSync(), hasLength(1));

    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Giao diện'))).brightness,
      Brightness.dark,
    );
    await tester.ensureVisible(find.text('Quản lý dung lượng'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quản lý dung lượng'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Xóa tất cả'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa tất cả'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa hết'));
    await until(tester, find.text('Đã xóa tất cả.'));
    expect(library.root.listSync(), isEmpty);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('mọi trang con của Cài đặt, cả khi chữ to', (tester) async {
    for (final scale in [1.0, 2.0]) {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        UnboxyApp(data: Future.value(appData(items: {'Ảnh': 900}))),
      );
      await until(tester, find.text('Gần đây'));
      await tester.tap(find.byKey(const ValueKey('tab-2')));
      await tester.pumpAndSettle();
      for (final page in [
        'Quản lý dung lượng',
        'Hướng dẫn',
        'Định dạng mở được',
        'Giới thiệu Unboxy',
        'Chính sách riêng tư',
        'Giấy phép phần mềm',
      ]) {
        await tester.ensureVisible(find.text(page).first);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(find.text(page).first);
        // Hướng dẫn có hộp cử động liên tục nên không chờ đứng yên được.
        for (var i = 0; i < 20; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        await tester.drag(
          find.byType(CustomScrollView).last,
          const Offset(0, -500),
        );
        await tester.pump(const Duration(seconds: 1));
        expect(find.byTooltip('Quay lại'), findsWidgets, reason: page);
        await tester.tap(find.byTooltip('Quay lại').last);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 60));
        }
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('đổi sang tiếng Anh ngay, không sót chữ tiếng Việt', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 5000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final accents = RegExp('[À-ÿĀ-ſƠ-ư\u1ea0-\u1ef9]');
    void noVietnamese(String where) {
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        final value = text.data ?? '';
        // Tên ngôn ngữ luôn viết bằng chính ngôn ngữ đó.
        if (value == 'Tiếng Việt') continue;
        expect(value, isNot(contains(accents)), reason: where);
      }
      for (final tip in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
        expect(tip.message ?? '', isNot(contains(accents)), reason: where);
      }
    }

    Future<void> run([int frames = 20]) async {
      for (var i = 0; i < frames; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(
      UnboxyApp(data: Future.value(appData(items: {'Photos': 900}))),
    );
    await until(tester, find.text('Gần đây'));
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await run();
    await tester.tap(find.text('Ngôn ngữ'));
    await run();
    await tester.tap(find.text('English'));
    await run();
    // Vẫn ở trang Cài đặt, và cả ba trang đã đổi chữ.
    expect(find.text('Appearance'), findsOneWidget);
    noVietnamese('ba trang chính');
    for (final page in [
      'Language',
      'Manage storage',
      'Help',
      'Supported formats',
      'About Unboxy',
      'Privacy policy',
      'Software licenses',
      'Show the introduction again',
    ]) {
      // Tiêu đề nhóm "Help" trùng tên với dòng "Help".
      await tester.tap(find.text(page).last);
      await run();
      // Trang mới đã che Cài đặt; bảng chọn ngôn ngữ thì không.
      expect(
        find.text('Appearance'),
        page == 'Language' ? findsOneWidget : findsNothing,
        reason: page,
      );
      noVietnamese(page);
      if (page.startsWith('Show')) {
        final pages = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              (widget.properties.label ?? '').startsWith('Page 1 of '),
        );
        expect(pages, findsOneWidget);
      }
      if (page == 'Help') {
        const questions = [
          'How do I open a multi-part archive?',
          'Can I take just a few files?',
          'What if I forgot the password?',
          'Why does the app say a file is damaged?',
          'Where are the extracted files?',
        ];
        for (final question in questions) {
          await tester.tap(find.text(question));
          await run(10);
          noVietnamese(question);
        }
      }
      await tester.binding.handlePopRoute();
      await run();
    }
    final saved = Settings(File(p.join(temp.path, 'settings.json')));
    expect(saved.language, AppLanguage.english);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('giải nén bằng tiếng Anh, chữ to', (tester) async {
    setLanguage(AppLanguage.english);
    tester.view
      ..physicalSize = const Size(320, 640)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(archive('rar5.rar'));
    await until(tester, find.text('Extract all'));
    await tester.tap(find.text('Extract all'));
    await until(tester, find.text('Extracted 3 files'));
    expect(find.text('Done'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    await until(tester, find.textContaining(' items'));
    await tester.pumpAndSettle();
  });

  testWidgets('nút lùi đưa về Trang chủ', (tester) async {
    await tester.pumpWidget(UnboxyApp(data: Future.value(appData())));
    await until(tester, find.text('Chọn file nén'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const ValueKey('tab-2')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.byKey(const ValueKey('tab-0'))),
      isSemantics(isSelected: true),
    );
  });

  testWidgets('xem ảnh: vuốt sang ảnh khác, ảnh hỏng có lối ra', (
    tester,
  ) async {
    final good = p.absolute('store', 'icon-512.png');
    final bad = File(p.join(temp.path, 'hỏng.jpg'))..writeAsStringSync('x');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        scrollBehavior: const SoftScroll(),
        home: ImageScreen(paths: [good, bad.path], initial: 0),
      ),
    );
    expect(find.text('Ảnh 1 trong 2'), findsOneWidget);
    double zoom() => tester
        .widget<InteractiveViewer>(find.byType(InteractiveViewer).first)
        .transformationController!
        .value
        .getMaxScaleOnAxis();
    for (final expected in [2.5, 1.0]) {
      final at = tester.getCenter(find.byType(PageView));
      await tester.tapAt(at);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(at);
      await tester.pumpAndSettle();
      expect(zoom(), closeTo(expected, 0.01));
    }
    // Chụm hai ngón để phóng to rồi thu lại.
    final center = tester.getCenter(find.byType(PageView));
    for (final (from, to) in [(40.0, 140.0), (200.0, 40.0)]) {
      final a = await tester.startGesture(center - Offset(from, 0));
      final b = await tester.startGesture(center + Offset(from, 0));
      for (var i = 1; i <= 10; i++) {
        final x = from + (to - from) * i / 10;
        await a.moveTo(center - Offset(x, 0));
        await b.moveTo(center + Offset(x, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
      expect(zoom(), to > from ? greaterThan(1.5) : closeTo(1, 0.01));
    }
    // Kéo từ từ bằng ngón tay, giống người dùng thật hơn là hất nhanh.
    await tester.timedDrag(
      find.byType(PageView),
      const Offset(-600, 0),
      const Duration(milliseconds: 250),
    );
    await tester.pumpAndSettle();
    expect(find.text('hỏng.jpg'), findsOneWidget);
    await until(tester, find.text('Mở bằng app khác'));
  });

  test('phiên bản trong Cài đặt khớp pubspec', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('version: $appVersion+'),
    );
  });

  test('tên mới', () {
    final old = p.join(temp.path, 'cũ.txt');
    File(old).createSync();
    File(p.join(temp.path, 'khác.txt')).createSync();
    expect(nameProblem('mới.txt', old), isNull);
    expect(nameProblem('cũ.txt', old), isNull);
    for (final bad in ['', '  ', '../x', r'a\b', '.ẩn', 'khác.txt']) {
      expect(nameProblem(bad, old), isNotNull, reason: bad);
    }
  });

  test('ngày và chữ không dấu', () {
    final now = DateTime(2026, 12, 24, 8);
    expect(formatDay(DateTime(2026, 12, 24, 1), now: now), 'hôm nay');
    expect(formatDay(DateTime(2026, 12, 23, 23), now: now), 'hôm qua');
    expect(formatDay(DateTime(2026, 11, 2), now: now), '2/11');
    expect(formatDay(DateTime(2025, 11, 2), now: now), '2/11/2025');
    expect(formatSize(1536), '1,5 KB');
    setLanguage(AppLanguage.english);
    expect(formatDay(DateTime(2026, 12, 24, 1), now: now), 'today');
    expect(formatDay(DateTime(2025, 11, 2), now: now), 'Nov 2, 2025');
    expect(formatSize(1536), '1.5 KB');
    expect(plural(1, 'file'), '1 file');
    expect(plural(3, 'file'), '3 files');
    expect(plainText('Ảnh ĐÀ LẠT'), 'anh da lat');
    expect(plainText('A\u0309nh'), 'anh');
  });
}
