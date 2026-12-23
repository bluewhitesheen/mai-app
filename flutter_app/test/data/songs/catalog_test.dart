import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/catalog_fixture.dart';

void main() {
  group('fixture', () {
    final catalog = loadCatalogSample();

    test('基本欄位、宴預設不匯入', () {
      expect(catalog.updateTime, '2026-12-04T13:15:27.784Z');
      expect(catalog.versions, hasLength(28));
      expect(catalog.versions.first.name, 'maimai');
      expect(catalog.versions.last.name, 'MAGiCAL');
      expect(catalog.versions.last.releaseDate, '2026-09-17');
      expect(catalog.songs, hasLength(15));
      expect(catalog.songs.any((s) => s.isUtage), isFalse);
      expect(catalog.charts.any((c) => c.type == ChartTypeCode.utage), isFalse);

      final link = catalog.songs.firstWhere((s) => s.id == 'Link');
      expect(link.title, 'Link');
      expect(link.category, 'maimai');
      expect(link.bpm, 132);
      expect(link.versionId, versionIdOf(catalog, 'maimai PLUS'));
      final link2 = catalog.songs.firstWhere((s) => s.id == 'Link (2)');
      expect(link2.title, 'Link');
      expect(link2.category, 'niconico＆ボーカロイド');
    });

    test('全形空白標題不 trim', () {
      final s = catalog.songs.firstWhere((s) => s.id == '\u3000');
      expect(s.title, '\u3000');
    });

    test('定數：internalLevel 是 null 就存 null，不用估計值', () {
      final basic = chartOf(catalog, 'Link', 'std', 'basic');
      expect(basic.levelJp, '6');
      expect(basic.constantJp, isNull);
      expect(basic.constantIntl, isNull);
      expect(chartOf(catalog, 'Link', 'std', 'remaster').constantJp, 13.5);
    });

    test('國際版用 regionOverrides.intl', () {
      final w = chartOf(catalog, 'ワードワードワード', 'dx', 'master');
      expect((w.levelJp, w.constantJp), ('13+', 13.7));
      expect((w.levelIntl, w.constantIntl), ('13', 13.4));

      // 沒有覆寫：兩邊一樣
      final e = chartOf(catalog, 'ワードワードワード', 'dx', 'expert');
      expect((e.levelIntl, e.constantIntl), ('9+', 9.9));

      // 只覆寫了等級、沒覆寫定數：日版定數對不上，國際版存 null
      final love = chartOf(catalog, 'Love You', 'std', 'advanced');
      expect((love.levelJp, love.constantJp), ('7', 7.5));
      expect((love.levelIntl, love.constantIntl), ('6', null));
    });

    test('版本：譜面沒有 version 用歌曲的，國際版覆寫 version', () {
      final t = chartOf(catalog, '全世界共通リズム感テスト', 'std', 'master');
      expect(t.inJp, isFalse);
      expect(t.inIntl, isTrue);
      expect(t.versionJpId, versionIdOf(catalog, 'ORANGE PLUS'));
      expect(t.versionIntlId, versionIdOf(catalog, 'Splash'));

      final m = chartOf(catalog, '魔法仕掛けのファンタジア', 'dx', 'master');
      expect(m.versionJpId, versionIdOf(catalog, 'MAGiCAL'));
      expect(m.versionIntlId, versionIdOf(catalog, 'CiRCLE PLUS'));
    });

    test('目前版本與新曲：日版 MAGiCAL＋CiRCLE PLUS、國際版 CiRCLE PLUS＋CiRCLE', () {
      expect(catalog.currentVersionJp, versionIdOf(catalog, 'MAGiCAL'));
      expect(catalog.currentVersionIntl, versionIdOf(catalog, 'CiRCLE PLUS'));

      CatalogChart master(String id) => chartOf(catalog, id, 'dx', 'master');
      // CiRCLE：國際版新曲、日版舊曲
      expect(master('CiRCLE CAMPAiGN').isNewIntl, isTrue);
      expect(master('CiRCLE CAMPAiGN').isNewJp, isFalse);
      // CiRCLE PLUS：兩邊都是新曲
      expect(master('KNØCK ØUT!!').isNewIntl, isTrue);
      expect(master('KNØCK ØUT!!').isNewJp, isTrue);
      // MAGiCAL（國際版覆寫成 CiRCLE PLUS）
      expect(master('魔法仕掛けのファンタジア').isNewJp, isTrue);
      expect(master('魔法仕掛けのファンタジア').isNewIntl, isTrue);
      // PRiSM PLUS：兩邊都是舊曲
      expect(master('Fraq').isNewIntl, isFalse);
      expect(master('Fraq').isNewJp, isFalse);
    });

    test('已下架的譜面：in_jp／in_intl 都是 false，但還是會匯入', () {
      final c = chartOf(catalog, '君の知らない物語', 'std', 'master');
      expect(c.inJp, isFalse);
      expect(c.inIntl, isFalse);
      expect(c.constantJp, isNull);
    });

    test('includeUtage：宴可以存進同一組資料表', () {
      final withUtage = loadCatalogSample(includeUtage: true);
      final utage = withUtage.songs.firstWhere((s) => s.id == '(宴) Love You');
      expect(utage.isUtage, isTrue);
      expect(utage.title, 'Love You');
      final chart = chartOf(withUtage, '(宴) Love You', 'utage', '【協】');
      expect(chart.levelJp, '*');
      expect(chart.constantJp, isNull);
      expect(chart.isNewJp, isFalse);
      // 宴不影響目前版本
      expect(withUtage.currentVersionJp, catalog.currentVersionJp);
    });

    test('newChartFlags 可以指定目前版本（之後讓使用者選版本用）', () {
      final prism = versionIdOf(catalog, 'PRiSM PLUS');
      final flagged = newChartFlags(
        catalog.charts,
        currentJp: prism,
        currentIntl: prism,
      );
      final fraq = flagged.firstWhere(
        (c) => c.songId == 'Fraq' && c.difficulty == 'master',
      );
      expect(fraq.isNewIntl, isTrue);
    });
  });

  test('格式錯誤丟 FormatException', () {
    expect(() => parseCatalog([]), throwsFormatException);
    expect(() => parseCatalog({'songs': []}), throwsFormatException);
    expect(
      () => parseCatalog({
        'updateTime': 'x',
        'versions': [],
        'songs': [
          {'songId': 'a', 'title': 'a', 'category': 'maimai', 'sheets': 'x'},
        ],
      }),
      throwsFormatException,
    );
  });

  test('完整 data.json 可以轉換', () {
    if (!fullDataJson.existsSync()) {
      markTestSkipped('找不到 repo 根目錄的 data.json');
      return;
    }
    final json = jsonDecode(fullDataJson.readAsStringSync());
    final catalog = parseCatalog(json);

    // T15 報告的數字：1893 首、7531 譜面，其中宴 183 首／183 譜面
    expect(catalog.songs, hasLength(1893 - 183));
    expect(catalog.charts, hasLength(7531 - 183));
    expect(catalog.songs.map((s) => s.id).toSet(), hasLength(1710));
    expect(
      catalog.charts.map((c) => (c.songId, c.type, c.difficulty)).toSet(),
      hasLength(catalog.charts.length),
    );
    expect(catalog.songs.where((s) => s.title == 'Link'), hasLength(2));
    expect(catalog.songs.where((s) => s.title == '\u3000'), hasLength(1));

    expect(catalog.currentVersionJp, versionIdOf(catalog, 'MAGiCAL'));
    expect(catalog.currentVersionIntl, versionIdOf(catalog, 'CiRCLE PLUS'));

    final intl = catalog.charts.where((c) => c.inIntl).toList();
    expect(intl, hasLength(6112));
    // 報告 §3.3：國際版新曲 546 個譜面
    expect(intl.where((c) => c.isNewIntl), hasLength(546));

    // 可玩的 Lv7 以上譜面都有定數（報告 §2）
    double levelValue(String l) =>
        double.parse(l.replaceAll('+', '')) + (l.endsWith('+') ? 0.6 : 0);
    for (final c in catalog.charts) {
      if (c.inJp && levelValue(c.levelJp) >= 7) {
        expect(c.constantJp, isNotNull, reason: '${c.songId} ${c.difficulty}');
      }
      if (c.inIntl && levelValue(c.levelIntl) >= 7) {
        expect(
          c.constantIntl,
          isNotNull,
          reason: '${c.songId} ${c.difficulty}',
        );
      }
    }
    expect(catalog.charts.every((c) => c.versionJpId != null), isTrue);
  });
}
