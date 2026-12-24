// 版本檔的解析。
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/ota/ota_client.dart';
import 'package:mai_app/data/ota/ota_manifest.dart';

import '../../support/ota_support.dart';

void main() {
  OtaManifest parse(void Function(Map<String, Object?> json) edit) {
    final json = sampleManifestJson();
    edit(json);
    return parseOtaManifest(utf8.encode(jsonEncode(json)));
  }

  Map<String, Object?> catalogOf(Map<String, Object?> json) =>
      json['catalog']! as Map<String, Object?>;

  test('範例', () {
    final m = parse((_) {});
    expect(m.catalog.formatVersion, 1);
    expect(m.catalog.dataVersion, '2026-12-19+05d16746ec66');
    expect(m.catalog.sourceDate, '2026-12-19');
    expect(
      '${m.catalog.url}',
      'https://p.example/v1/catalog/catalog-d229de03138c2dd0.json',
    );
    expect(m.catalog.sha256, startsWith('d229de03138c2dd0'));
    expect(m.catalog.bytes, 1120566);
    expect(m.catalog.songCount, 1716);
    expect(m.catalog.chartCount, 7372);
    expect('${m.covers!.baseUrl}', 'https://p.example/covers/');
  });

  test('忽略不認得的欄位', () {
    final m = parse((j) {
      j['extra'] = {'a': 1};
      catalogOf(j)['extra'] = [1];
      (j['covers']! as Map<String, Object?>)['extra'] = 'x';
      j.remove('publishedAt');
    });
    expect(m.catalog.songCount, 1716);
  });

  test('manifestVersion 不是 1：不支援，後面的內容不看', () {
    for (final v in [0, 2]) {
      expect(
        () => parseOtaManifest(utf8.encode('{"manifestVersion":$v}')),
        throwsOta(OtaErrorKind.unsupportedVersion),
      );
    }
    expect(
      () => parse((j) => j['manifestVersion'] = '1'),
      throwsOta(OtaErrorKind.invalidContent),
    );
  });

  test('不支援的 formatVersion、太大的 bytes 照樣解析，封面設定才能套用', () {
    final m = parse((j) {
      catalogOf(j)['formatVersion'] = 2;
      catalogOf(j)['bytes'] = 1 << 40;
    });
    expect(m.catalog.formatVersion, 2);
    expect(m.covers, isNotNull);
  });

  test('不是 JSON、不是物件、不是 UTF-8', () {
    for (final bytes in [
      utf8.encode('<!DOCTYPE html>'),
      utf8.encode('[]'),
      <int>[],
      <int>[0xff, 0xfe],
    ]) {
      expect(
        () => parseOtaManifest(bytes),
        throwsOta(OtaErrorKind.invalidContent),
      );
    }
  });

  test('catalog 的欄位缺少或格式不對', () {
    for (final (key, bad) in [
      ('formatVersion', '1'),
      ('dataVersion', ''),
      ('sourceDate', '2026/12/19'),
      ('sha256', 'd229'),
      ('bytes', 0),
      ('songCount', 0),
      ('chartCount', 1.5),
      ('url', 1),
    ]) {
      expect(
        () => parse((j) => catalogOf(j)[key] = bad),
        throwsOta(OtaErrorKind.invalidContent),
        reason: key,
      );
      expect(
        () => parse((j) => catalogOf(j).remove(key)),
        throwsOta(OtaErrorKind.invalidContent),
        reason: '缺少 $key',
      );
    }
    expect(
      () => parse((j) => j.remove('catalog')),
      throwsOta(OtaErrorKind.invalidContent),
    );
  });

  test('網址只收 https', () {
    for (final bad in ['http://p.example/a', '/a', 'http://127.0.0.1/a']) {
      expect(
        () => parse((j) => catalogOf(j)['url'] = bad),
        throwsOta(OtaErrorKind.badUrl),
        reason: bad,
      );
      expect(
        () => parse((j) => j['covers'] = {'baseUrl': bad}),
        throwsOta(OtaErrorKind.badUrl),
        reason: bad,
      );
    }
  });

  group('covers', () {
    final name = '${'0a' * 32}.png';

    test('null 是停用；缺少欄位或型別不對要報錯，不能當成停用', () {
      expect(parse((j) => j['covers'] = null).covers, isNull);
      for (final edit in <void Function(Map<String, Object?>)>[
        (j) => j.remove('covers'),
        (j) => j['covers'] = 'https://p.example/covers/',
        (j) => j['covers'] = <String, Object?>{},
        (j) => j['covers'] = {'baseUrl': null},
      ]) {
        expect(() => parse(edit), throwsOta(OtaErrorKind.invalidContent));
      }
    });

    test('baseUrl 結尾有沒有 / 都能接上檔名', () {
      for (final (base, expected) in [
        ('https://p.example/covers/', 'https://p.example/covers/$name'),
        ('https://p.example/covers', 'https://p.example/covers/$name'),
        ('https://p.example', 'https://p.example/$name'),
        ('https://p.example:8443/a%20b/', 'https://p.example:8443/a%20b/$name'),
      ]) {
        final covers = parse((j) => j['covers'] = {'baseUrl': base}).covers!;
        expect('${covers.urlOf(name)}', expected);
      }
    });

    test('baseUrl 帶 query 或 fragment 拒絕', () {
      for (final bad in [
        'https://p.example/covers/?a=1',
        'https://p.example/?dir=',
        'https://p.example/covers/#x',
      ]) {
        expect(
          () => parse((j) => j['covers'] = {'baseUrl': bad}),
          throwsOta(OtaErrorKind.badUrl),
          reason: bad,
        );
      }
    });

    test('檔名不合格式就沒有網址', () {
      final covers = parse((_) {}).covers!;
      for (final bad in [
        '',
        '../$name',
        'https://evil.example/$name',
        '//evil.example/$name',
        name.toUpperCase(),
        '$name\n',
        '${'0a' * 31}.png',
        '${'0a' * 32}.webp',
      ]) {
        expect(covers.urlOf(bad), isNull, reason: bad);
      }
    });
  });
}
