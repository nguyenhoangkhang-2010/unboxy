import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:unboxy/archive/archive_service.dart';
import 'package:unboxy/archive/output.dart';
import 'package:unboxy/archive/volumes.dart';
import 'package:koni_archive/io.dart';
import 'package:path/path.dart' as p;

String fixture(String name) => p.join('test', 'fixtures', name);

Matcher failsWith(FailureKind kind) => throwsA(
  isA<ArchiveFailure>().having((failure) => failure.kind, 'kind', kind),
);

void main() {
  late Directory work;
  setUp(() => work = Directory.systemTemp.createTempSync('unboxy_test'));
  tearDown(() => work.deleteSync(recursive: true));

  String staging() => p.join(work.path, 'staging');
  ExtractTask start(List<String> paths, {String? password, Set<int>? only}) =>
      ExtractTask.start(
        paths,
        stagingDir: staging(),
        password: password,
        only: only,
        onProgress: (_) {},
      );
  File out(String path) => File(p.join(staging(), 'out', path));

  void expectSampleTree() {
    expect(out('chào.txt').readAsStringSync(), contains('Xin chào Việt Nam'));
    expect(out(p.join('thư mục', 'số liệu.bin')).lengthSync(), 150000);
    expect(out('rỗng.txt').lengthSync(), 0);
  }

  List<String> volumes(String prefix) => [
    for (final file in Directory(p.join('test', 'fixtures')).listSync())
      if (p.basename(file.path).startsWith(prefix)) file.path,
  ];

  final samples = <String, String?>{
    'rar5.rar': null,
    'rar4.rar': null,
    'solid.rar': null,
    'rar5_p.rar': 'matkhẩu',
    'rar5_hp.rar': 'secret',
    'rar4_p.rar': 'secret',
    'rar4_hp.rar': 'secret',
    'basic.zip': null,
    'zip_p.zip': 'secret',
    'basic.tar.gz': null,
  };
  for (final MapEntry(key: name, value: password) in samples.entries) {
    test('giải nén $name', () async {
      final listing = await listArchive(
        [fixture(name)],
        workDir: work.path,
        password: password,
      );
      expect(listing.files.where((f) => f.size == 150000), hasLength(1));
      expect(listing.isEncrypted, password != null);

      final report = await start([fixture(name)], password: password).result;
      expect(report.fileCount, 3);
      expect(report.failed, isEmpty);
      expectSampleTree();
    });

    test('chỉ lấy một file trong $name', () async {
      final listing = await listArchive(
        [fixture(name)],
        workDir: work.path,
        password: password,
      );
      for (final wanted in listing.files.where((f) => f.size > 0)) {
        final report = await start(
          [fixture(name)],
          password: password,
          only: {wanted.index},
        ).result;
        expect(report.fileCount, 1);
        expect(report.failed, isEmpty);
        expect(report.skippedLinks, 0);
        final files = Directory(
          p.join(staging(), 'out'),
        ).listSync(recursive: true).whereType<File>();
        expect(files.single.lengthSync(), wanted.size);
        expect(p.basename(files.single.path), p.basename(wanted.path));
        Directory(staging()).deleteSync(recursive: true);
      }
    });

    if (password == null) continue;
    test('$name: thiếu và sai mật khẩu', () async {
      await expectLater(
        start([fixture(name)]).result,
        failsWith(FailureKind.needPassword),
      );
      await expectLater(
        start([fixture(name)], password: 'sai').result,
        failsWith(FailureKind.wrongPassword),
      );
      expect(Directory(staging()).existsSync(), isFalse);
    });
  }

  for (final prefix in ['vol.part', 'old.r']) {
    test('bộ nhiều phần $prefix nằm ở các thư mục khác nhau', () async {
      final scattered = <String>[];
      for (final (index, path) in volumes(prefix).reversed.indexed) {
        final dir = Directory(p.join(work.path, '$index'))..createSync();
        scattered.add(
          File(path).copySync(p.join(dir.path, p.basename(path))).path,
        );
      }
      expect(scattered.length, greaterThan(2));
      final listing = await listArchive(scattered, workDir: work.path);
      expect(listing.files, hasLength(3));
      final report = await start(scattered).result;
      expect(report.fileCount, 3);
      expectSampleTree();
      Directory(staging()).deleteSync(recursive: true);

      // File lớn trải qua cả ba phần.
      final big = listing.files.singleWhere((f) => f.size == 150000);
      await start(scattered, only: {big.index}).result;
      expect(out(p.join('thư mục', 'số liệu.bin')).lengthSync(), 150000);
      expect(out('chào.txt').existsSync(), isFalse);
    });
  }

  test('chọn bản sao mà không chọn bản gốc', () async {
    // "b sao" và "c sao" trong file RAR chỉ là tham chiếu tới "a goc".
    final path = fixture('sao.rar');
    for (final only in [
      {1},
      {2},
      {1, 3},
      {0, 2},
    ]) {
      final report = await start([path], only: only).result;
      expect(report.fileCount, only.length);
      expect(report.failed, isEmpty);
      const names = ['a goc.txt', 'b sao.txt', 'c sao.txt', 'd khac.txt'];
      final got = [
        for (final file in Directory(p.join(staging(), 'out')).listSync())
          p.basename(file.path),
      ]..sort();
      expect(got, [for (final index in only) names[index]]);
      final copy = out(names[only.first]).readAsStringSync();
      expect(copy, contains('Nội dung giống nhau'));
      Directory(staging()).deleteSync(recursive: true);
    }
    expect((await start([path]).result).fileCount, 4);
  });

  test('chọn đúng một trong hai file trùng tên', () async {
    final listing = await listArchive([
      fixture('evil.zip'),
    ], workDir: work.path);
    final twins = listing.files.where((f) => f.path == 'trung.txt').toList();
    expect(twins, hasLength(2));
    final contents = <String>{};
    for (final twin in twins) {
      await start([fixture('evil.zip')], only: {twin.index}).result;
      contents.add(out('trung.txt').readAsStringSync());
      Directory(staging()).deleteSync(recursive: true);
    }
    expect(contents, hasLength(2));
  });

  test('bộ nhiều phần bị thiếu báo rõ tên phần', () async {
    final first = File(
      volumes('vol.part').firstWhere((path) => path.contains('part1')),
    ).copySync(p.join(work.path, 'vol.part1.rar'));
    await expectLater(
      start([first.path]).result,
      throwsA(
        isA<ArchiveFailure>()
            .having((f) => f.kind, 'kind', FailureKind.missingVolume)
            .having((f) => f.detail, 'detail', 'vol.part2.rar'),
      ),
    );
  });

  test('7z, có và không có mật khẩu', () async {
    final data = Uint8List.fromList(utf8.encode('Nội dung 7z ' * 5000));
    for (final password in [null, 'secret']) {
      final path = p.join(work.path, 'mau_$password.7z');
      final writer = await createArchiveFile(
        path,
        format: const SevenZWriteFormat(),
        options: ArchiveWriteOptions(password: password),
      );
      await writer.addBytes(ArchiveEntrySpec(path: 'a/tài liệu.txt'), data);
      await writer.close();
      if (password != null) {
        await expectLater(
          start([path]).result,
          failsWith(FailureKind.needPassword),
        );
        await expectLater(
          start([path], password: 'sai').result,
          failsWith(FailureKind.wrongPassword),
        );
      }
      await start([path], password: password).result;
      expect(out(p.join('a', 'tài liệu.txt')).readAsBytesSync(), data);
      Directory(staging()).deleteSync(recursive: true);
    }
  });

  test('gzip một file', () async {
    final report = await start([fixture('ghi chu.txt.gz')]).result;
    expect(report.fileCount, 1);
    expect(out('ghi chu.txt').readAsStringSync(), 'mot file don\n');
    expect(Directory(staging()).listSync(), hasLength(1));
  });

  test('bỏ qua symlink', () async {
    final report = await start([fixture('basic.tar.gz')]).result;
    expect(report.skippedLinks, 1);
    expect(
      FileSystemEntity.typeSync(out('link').path),
      FileSystemEntityType.notFound,
    );
  });

  test('đường dẫn độc hại không thoát ra ngoài, trùng tên không mất', () async {
    final report = await start([fixture('evil.zip')]).result;
    expect(report.fileCount, 4);
    final names = [
      for (final file in Directory(p.join(staging(), 'out')).listSync())
        p.basename(file.path),
    ]..sort();
    expect(names, ['abs.txt', 'thoat.txt', 'trung (2).txt', 'trung.txt']);
    expect(work.listSync(), hasLength(1));
  });

  test('file hỏng và file lạ', () async {
    final bytes = File(fixture('rar5.rar')).readAsBytesSync();
    final cut = File(p.join(work.path, 'cut.rar'))
      ..writeAsBytesSync(bytes.sublist(0, 400));
    await expectLater(start([cut.path]).result, throwsA(isA<ArchiveFailure>()));
    final text = File(p.join(work.path, 'x.zip'))
      ..writeAsStringSync('không phải file nén');
    await expectLater(
      start([text.path]).result,
      failsWith(FailureKind.unsupported),
    );
  });

  test('hủy giữa chừng thì xóa phần viết dở', () async {
    final task = start([fixture('rar5.rar')])..cancel();
    await expectLater(task.result, failsWith(FailureKind.cancelled));
    expect(Directory(staging()).existsSync(), isFalse);
  });

  test('safeRelativePath', () {
    expect(safeRelativePath(r'C:\a\..\b.txt'), p.join('a', 'b.txt'));
    expect(safeRelativePath('../..'), isNull);
    final long = safeRelativePath('${'ậ' * 200}.txt')!;
    expect(utf8.encode(long).length, lessThanOrEqualTo(255));
    expect(long, endsWith('ậ.txt'));
  });

  test('sắp thứ tự phần', () {
    expect(orderVolumes(['x.part10.rar', 'x.part2.rar', 'x.part1.rar']), [
      'x.part1.rar',
      'x.part2.rar',
      'x.part10.rar',
    ]);
    expect(orderVolumes(['x.r01', 'x.r00', 'x.rar']), [
      'x.rar',
      'x.r00',
      'x.r01',
    ]);
    expect(
      () => orderVolumes(['a.zip', 'b.zip']),
      failsWith(FailureKind.notOneSet),
    );
    expect(archiveTitle('/tmp/Phim.part1.rar'), 'Phim');
    expect(archiveTitle('nguon.tar.gz'), 'nguon');
  });
}
