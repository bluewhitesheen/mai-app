// 發佈端轉檔：JP-maimai-Net 的機廳 CSV → app 內建的精簡格式。
import 'dart:io';

import 'src/arcade_builder.dart';

const _usage =
    '用法：dart run tool/build_arcades.dart <JP-maimai-Net 資料夾> '
    '[--out assets/arcades.json]';

void main(List<String> args) {
  if (args.length == 1 && (args.single == '-h' || args.single == '--help')) {
    stdout.writeln(_usage);
    return;
  }
  final valid =
      (args.length == 1 || args.length == 3) &&
      !args.first.startsWith('-') &&
      (args.length == 1 || (args[1] == '--out' && !args[2].startsWith('-')));
  if (!valid) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  final source = Directory(args.first).uri;
  final out = args.length == 3 ? args[2] : 'assets/arcades.json';
  try {
    final built = buildArcades(
      File.fromUri(source.resolve('data/arcades.csv')).readAsStringSync(),
      File.fromUri(source.resolve('data/data_date.txt')).readAsStringSync(),
    );
    for (final warning in built.warnings) {
      stderr.writeln('警告：$warning');
    }
    File(out)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(built.json);
    stdout.writeln(
      '寫入 $out：機廳 ${built.count} 間'
      '（歇業略過 ${built.closed} 間、座標無效略過 ${built.invalidCoordinates} 間）',
    );
  } on FormatException catch (e) {
    stderr.writeln('轉檔失敗：${e.message}');
    exitCode = 1;
  } on FileSystemException catch (e) {
    stderr.writeln('機廳資料讀寫失敗：${e.message}');
    exitCode = 1;
  }
}
