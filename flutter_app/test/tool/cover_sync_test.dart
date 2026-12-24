import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_catalog.dart' as cli;
import '../../tool/src/cover_sync.dart';

String _name(String digit) => '${digit * 64}.png';

void main() {
  late Directory root, source, destination;
  File file(Directory dir, String name) => File.fromUri(dir.uri.resolve(name));

  setUp(() {
    root = Directory.systemTemp.createTempSync('mai_cover_sync');
    source = Directory.fromUri(root.uri.resolve('source/'))..createSync();
    destination = Directory.fromUri(root.uri.resolve('covers/'))..createSync();
    addTearDown(() => root.deleteSync(recursive: true));
  });

  test('新增、更新、清除未用封面，保留同內容、缺來源和其他檔案', () {
    final added = _name('1'), updated = _name('b'), same = _name('c');
    final missing = _name('d'), unused = _name('e'), kept = _name('f');
    for (final name in [added, updated, same, unused, 'other.png']) {
      file(source, name).writeAsStringSync('new');
    }
    for (final name in [updated, unused, kept, 'other.png', _name('A')]) {
      file(destination, name).writeAsStringSync('old');
    }
    final unchanged = file(destination, same)..writeAsStringSync('new');
    unchanged.setLastModifiedSync(DateTime.utc(2020));
    final before = unchanged.lastModifiedSync();
    final dir = Directory.fromUri(destination.uri.resolve('${_name('0')}/'))
      ..createSync();

    final result = syncCovers(
      source: source,
      destination: destination,
      imageNames: [added, updated, same, missing, kept, added, 'other.png'],
    );
    expect((result.added, result.updated, result.removed), (1, 1, 1));
    expect(result.missing, [missing, kept]);
    expect(file(destination, added).readAsStringSync(), 'new');
    expect(file(destination, updated).readAsStringSync(), 'new');
    expect(unchanged.lastModifiedSync(), before);
    expect(file(destination, missing).existsSync(), isFalse);
    expect(file(destination, unused).existsSync(), isFalse);
    expect(file(destination, kept).readAsStringSync(), 'old');
    expect(file(destination, 'other.png').readAsStringSync(), 'old');
    expect(file(destination, _name('A')).readAsStringSync(), 'old');
    expect(dir.existsSync(), isTrue);
  });

  test('指定不存在的來源資料夾時，轉檔工具不寫任何檔案', () {
    final originalExitCode = exitCode;
    addTearDown(() => exitCode = originalExitCode);
    final output = file(root, 'nested/catalog.json');
    cli.main([
      'test/fixtures/songs_sample.json',
      '--out',
      output.path,
      '--covers',
      file(root, 'missing').path,
    ]);
    expect(exitCode, 1);
    expect(output.parent.existsSync(), isFalse);
  });

  test('有 --covers 才同步輸出檔旁的封面', () {
    final output = file(root, 'catalog.json');
    final old = file(destination, _name('0'))..writeAsStringSync('old');
    final args = ['test/fixtures/songs_sample.json', '--out', output.path];
    cli.main(args);
    expect(output.existsSync(), isTrue);
    expect(old.existsSync(), isTrue);

    cli.main([...args, '--covers', source.path]);
    expect(old.existsSync(), isFalse);
  });
}
