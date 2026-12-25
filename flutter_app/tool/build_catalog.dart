// 發佈端轉檔：JP-maimai-Net 的 data/songs.json → 我們的精簡格式。
//
// 在 flutter_app/ 執行：
//   dart run tool/build_catalog.dart <songs.json 路徑> [--out assets/catalog.json]
//       [--covers <來源資料夾>] [--allow-missing-ids] [--notes <data.json>]
//   dart run tool/build_catalog.dart --notes-only assets/catalog.json --notes <data.json>
//
// - 同樣的輸入一定產生一模一樣的檔案（資料版本是上游日期＋內容 hash）。
// - 輸出檔已經存在時，會比對舊檔的歌曲 id：舊檔有、新檔沒有的 id 會列出來並停下，
//   確認是故意的（例如上游真的刪了歌）再加 --allow-missing-ids。
// - 寫檔前會用 app 的 parseCatalog 讀一次，確定 app 讀得懂。
//
// - 有給 --covers 時，寫完歌曲資料後同步封面到輸出檔旁的 covers/，缺圖只警告。
//
// 格式說明見 README.md「歌曲資料格式」。
import 'dart:convert';
import 'dart:io';

import 'package:mai_app/data/songs/catalog.dart';

import 'src/catalog_builder.dart';
import 'src/catalog_notes.dart';
import 'src/cover_sync.dart';

const _usage =
    '用法：dart run tool/build_catalog.dart <songs.json> '
    '[--out assets/catalog.json] [--covers <來源資料夾>] [--allow-missing-ids] '
    '[--notes <data.json>]\n'
    '      dart run tool/build_catalog.dart --notes-only <catalog.json> '
    '--notes <data.json>';

void main(List<String> args) {
  String? input;
  Directory? coverSource;
  String? outPath;
  String? notesPath;
  var notesOnly = false;
  var allowMissingIds = false;
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--out' when i + 1 < args.length && !args[i + 1].startsWith('--'):
        outPath = args[++i];
      case '--notes' when i + 1 < args.length && !args[i + 1].startsWith('--'):
        notesPath = args[++i];
      case '--notes-only':
        notesOnly = true;
      case '--covers' when i + 1 < args.length && !args[i + 1].startsWith('--'):
        coverSource = Directory(args[++i]);
      case '--allow-missing-ids':
        allowMissingIds = true;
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
  if (input == null ||
      (notesOnly &&
          (notesPath == null ||
              outPath != null ||
              coverSource != null ||
              allowMissingIds))) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }

  if (coverSource != null && !coverSource.existsSync()) {
    stderr.writeln('找不到封面來源資料夾');
    exitCode = 1;
    return;
  }

  final CatalogBuild built;
  final CatalogNotesBuild? notes;
  try {
    final inputFile = File(input);
    final source = inputFile.readAsStringSync();
    final notesData = notesPath == null
        ? null
        : jsonDecode(File(notesPath).readAsStringSync());
    if (notesOnly) {
      final result = addCatalogNotes(source, notesData);
      if (result.json != source) _replaceCatalog(inputFile, result.json);
      stdout.writeln('更新 $input（資料版本 ${result.catalog.dataVersion}）');
      _printNotes(result);
      return;
    }
    built = buildCatalog(jsonDecode(source));
    notes = notesPath == null ? null : addCatalogNotes(built.json, notesData);
  } on FileSystemException catch (e) {
    stderr.writeln('檔案作業失敗：${e.message}（${e.path}）');
    exitCode = 1;
    return;
  } on FormatException catch (e) {
    stderr.writeln('轉檔失敗：${e.message}');
    exitCode = 1;
    return;
  }

  final out = outPath ?? 'assets/catalog.json';
  final json = notes?.json ?? built.json;
  // app 讀不讀得懂
  final parsed = notes?.catalog ?? parseCatalog(jsonDecode(json));
  if (parsed.songs.length != built.songCount ||
      parsed.charts.length != built.chartCount) {
    stderr.writeln('轉出來的檔案 app 讀回來數量不一致，停止');
    exitCode = 1;
    return;
  }

  final outFile = File(out);
  if (outFile.existsSync()) {
    final missing = missingSongIds(outFile.readAsStringSync(), json);
    if (missing == null) {
      stderr.writeln('注意：舊的 $out 讀不懂，沒有比對歌曲 id');
    } else if (missing.isNotEmpty) {
      stderr.writeln('舊檔有、新檔沒有的歌曲 id（${missing.length} 個）：');
      for (final id in missing) {
        stderr.writeln('  $id');
      }
      if (!allowMissingIds) {
        stderr.writeln('沒有寫檔。確認是故意的再加 --allow-missing-ids');
        exitCode = 2;
        return;
      }
    }
  }

  outFile.parent.createSync(recursive: true);
  final bytes = utf8.encode(json);
  outFile.writeAsBytesSync(bytes);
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
    );

  if (notes != null) _printNotes(notes);

  if (coverSource != null) {
    final result = syncCovers(
      source: coverSource,
      destination: Directory.fromUri(outFile.parent.uri.resolve('covers/')),
      imageNames: parsed.songs.map((song) => song.imageName),
    );
    for (final name in result.missing) {
      stderr.writeln('警告：來源缺少封面 $name');
    }
    stdout.writeln(
      '封面：新增 ${result.added}、更新 ${result.updated}、'
      '刪除 ${result.removed}、缺少 ${result.missing.length} 張',
    );
  }
}

// 先在同一個目錄寫好，再取代原檔，避免寫到一半留下不完整的目錄。
void _replaceCatalog(File file, String json) {
  final temporary = file.parent.createTempSync('.catalog-notes-');
  final output = File.fromUri(temporary.uri.resolve('catalog.json'));
  try {
    output.writeAsBytesSync(utf8.encode(json), flush: true);
    output.renameSync(file.absolute.path);
  } finally {
    if (output.existsSync()) output.deleteSync();
    temporary.deleteSync();
  }
}

void _printNotes(CatalogNotesBuild notes) {
  stdout.writeln('物量：有 ${notes.withNotes} 張、缺 ${notes.withoutNotes} 張');
  for (final title in notes.missingRegularTitles) {
    stdout.writeln('  缺物量的一般歌曲：$title');
  }
}
