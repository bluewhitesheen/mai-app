import 'dart:io';

final _coverName = RegExp(r'^[0-9a-f]{64}\.png$');

({int added, int updated, int removed, List<String> missing}) syncCovers({
  required Directory source,
  required Directory destination,
  required Iterable<String> imageNames,
}) {
  if (!source.existsSync()) {
    throw FileSystemException('找不到封面來源資料夾');
  }
  final wanted = imageNames.where(_coverName.hasMatch).toSet();
  destination.createSync(recursive: true);
  final available = {
    for (final file in source.listSync(followLinks: false).whereType<File>())
      file.uri.pathSegments.last: file,
  };
  final existing = {
    for (final file
        in destination.listSync(followLinks: false).whereType<File>())
      file.uri.pathSegments.last: file,
  };
  var added = 0, updated = 0, removed = 0;
  final missing = <String>[];
  for (final name in wanted.toList()..sort()) {
    final input = available[name];
    if (input == null) {
      missing.add(name);
      continue;
    }

    final output = File.fromUri(destination.uri.resolve(name));
    final entry = existing[name];
    if (entry == null &&
        FileSystemEntity.typeSync(output.path, followLinks: false) ==
            FileSystemEntityType.notFound) {
      input.copySync(output.path);
      added++;
    } else if (entry == null) {
      throw FileSystemException('封面目的地有衝突的檔名：$name');
    } else if (!_sameContents(input, entry)) {
      input.copySync(entry.path);
      updated++;
    }
  }

  for (final MapEntry(key: name, value: file) in existing.entries) {
    if (_coverName.hasMatch(name) && !wanted.contains(name)) {
      file.deleteSync();
      removed++;
    }
  }
  return (added: added, updated: updated, removed: removed, missing: missing);
}

bool _sameContents(File input, File output) {
  if (input.lengthSync() != output.lengthSync()) return false;
  final a = input.readAsBytesSync();
  final b = output.readAsBytesSync();
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
