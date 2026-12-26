// 發佈端轉檔：mai-bot 的 data.json（zetaraku 格式）→ 我們的精簡格式。
//
// 在 flutter_app/ 執行：
//   dart run tool/build_catalog.dart <data.json 路徑> [--out assets/catalog.json]
//       [--allow-missing-ids] [--allow-version-change]
//
// - 同樣的輸入一定產生一模一樣的檔案（資料版本是上游日期＋內容 hash）。
// - 輸出檔已經存在時會和舊檔比對，有下面的情況就列出來並停下：
//   - 舊檔有、新檔沒有的歌曲 id。確認是故意的（例如上游真的刪了歌）再加
//     --allow-missing-ids。
//   - 日版或國際版的目前版本變了（新曲枠會跟著換）。確認遊戲真的改版了再加
//     --allow-version-change。
// - 寫檔前會用 app 的 parseCatalog 讀一次，確定 app 讀得懂。
//
// 格式說明見 README.md「歌曲資料格式」。
import 'dart:convert';
import 'dart:io';

import 'package:mai_app/data/songs/catalog.dart';
import 'package:mai_app/data/songs/catalog_builder.dart';

const _usage =
    '用法：dart run tool/build_catalog.dart <data.json> '
    '[--out assets/catalog.json] [--allow-missing-ids] '
    '[--allow-version-change]';

void main(List<String> args) {
  String? input;
  String? outPath;
  var allowMissingIds = false;
  var allowVersionChange = false;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--out' when i + 1 < args.length && !args[i + 1].startsWith('--'):
        outPath = args[++i];
      case '--allow-missing-ids':
        allowMissingIds = true;
      case '--allow-version-change':
        allowVersionChange = true;
      case '-h' || '--help':
        stdout.writeln(_usage);
        return;
      case final a when !a.startsWith('-') && input == null:
        input = a;
      default:
        stderr.writeln('看不懂的參數：${args[i]}\n$_usage');
        exitCode = 64;
        return;
    }
  }
  if (input == null) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }

  final CatalogBuild built;
  try {
    built = buildCatalog(jsonDecode(File(input).readAsStringSync()));
  } on FileSystemException catch (e) {
    stderr.writeln('檔案作業失敗：${e.message}（${e.path}）');
    exitCode = 1;
    return;
  } on FormatException catch (e) {
    stderr.writeln('轉檔失敗：${e.message}');
    exitCode = 1;
    return;
  }

  // app 讀不讀得懂
  final parsed = parseCatalog(jsonDecode(built.json));
  if (parsed.songs.length != built.songCount ||
      parsed.charts.length != built.chartCount) {
    stderr.writeln('轉出來的檔案 app 讀回來數量不一致，停止');
    exitCode = 1;
    return;
  }

  final out = outPath ?? 'assets/catalog.json';
  final outFile = File(out);
  if (outFile.existsSync()) {
    final old = outFile.readAsStringSync();
    final missing = missingSongIds(old, built.json);
    final versionChanges = currentVersionChanges(old, parsed);
    if (missing == null || versionChanges == null) {
      stderr.writeln('注意：舊的 $out 讀不懂，沒有和它比對');
    }
    var stop = false;
    if (missing != null && missing.isNotEmpty) {
      stderr.writeln('舊檔有、新檔沒有的歌曲 id（${missing.length} 個）：');
      for (final id in missing) {
        stderr.writeln('  $id');
      }
      if (!allowMissingIds) {
        stderr.writeln('確認是故意的再加 --allow-missing-ids');
        stop = true;
      }
    }
    if (versionChanges != null && versionChanges.isNotEmpty) {
      stderr.writeln('目前版本變了，新曲枠會跟著換：');
      for (final change in versionChanges) {
        stderr.writeln('  $change');
      }
      if (!allowVersionChange) {
        stderr.writeln('確認遊戲真的改版了再加 --allow-version-change');
        stop = true;
      }
    }
    if (stop) {
      stderr.writeln('沒有寫檔。');
      exitCode = 2;
      return;
    }
  }

  outFile.parent.createSync(recursive: true);
  final bytes = utf8.encode(built.json);
  outFile.writeAsBytesSync(bytes);
  final withNotes = parsed.charts.where((c) => c.notes != null).length;
  stdout
    ..writeln('寫入 $out（${bytes.length} bytes）')
    ..writeln('  資料版本 ${parsed.dataVersion}')
    ..writeln(
      '  歌曲 ${built.songCount} 首、譜面 ${built.chartCount} 個'
      '（略過無前綴的舊宴 ${built.skippedUtageSongs} 首）',
    )
    ..writeln(
      '  目前版本：日版 ${built.currentVersionJp}、'
      '國際版 ${built.currentVersionIntl}',
    )
    ..writeln('  物量：有 $withNotes 張、缺 ${built.chartCount - withNotes} 張');
  for (final title in built.missingNotesTitles) {
    stdout.writeln('  缺物量的一般歌曲：$title');
  }
}
