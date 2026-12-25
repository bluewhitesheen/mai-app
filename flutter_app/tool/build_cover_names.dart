// 發佈端：官方歌曲清單 → app 內建的封面檔名清單（只有檔名，沒有圖）。
//
// 在 flutter_app/ 執行：
//   dart run tool/build_cover_names.dart <日版.json> <國際版.json> [--out assets/cover_names.txt]
//
// 清單的網址和格式見 README「歌曲封面」。
import 'dart:convert';
import 'dart:io';

final _fileName = RegExp(r'^([0-9a-f]{16})\.png$');

/// 一行一個檔名，照字母排；只有日版有的後面加 ` jp`（國際版的網站沒有那張圖）。
String buildCoverNames(Object? jp, Object? intl) {
  Set<String> names(Object? json) => {
    for (final song in json as List)
      _fileName.firstMatch((song as Map)['image_url'] as String)?.group(1) ??
          (throw FormatException('看不懂的封面檔名：${song['image_url']}')),
  };
  final intlNames = names(intl);
  final all = {...names(jp), ...intlNames}.toList()..sort();
  return [
    for (final name in all) intlNames.contains(name) ? name : '$name jp',
    '',
  ].join('\n');
}

void main(List<String> args) {
  if (args.length != 2 && !(args.length == 4 && args[2] == '--out')) {
    stderr.writeln(
      '用法：dart run tool/build_cover_names.dart <日版.json> <國際版.json> '
      '[--out assets/cover_names.txt]',
    );
    exitCode = 64;
    return;
  }
  Object? read(String path) => jsonDecode(File(path).readAsStringSync());
  final out = args.length == 4 ? args[3] : 'assets/cover_names.txt';
  final text = buildCoverNames(read(args[0]), read(args[1]));
  File(out).writeAsStringSync(text);
  stdout.writeln('寫入 $out（${text.split('\n').length - 1} 個檔名）');
}
