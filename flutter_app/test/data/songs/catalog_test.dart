import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/songs/catalog.dart';

import '../../support/catalog_fixture.dart';

void main() {
  group('物量', () {
    Map<String, Object?> fixtureWithNotes(Object? notes) {
      final json = loadCatalogSampleJson();
      final song = (json['songs'] as List).first as Map;
      final chart = (song['charts'] as List).first as Map;
      chart['notes'] = notes;
      return json;
    }

    test('解析後保留物量，未提供物量時為 null', () {
      final catalog = parseCatalog(fixtureWithNotes([1, 2, 3, 0, 4]));
      expect(catalog.charts.first.notes, [1, 2, 3, 0, 4]);
      expect(catalog.charts[1].notes, isNull);
      expect(() => catalog.charts.first.notes![0] = 0, throwsUnsupportedError);
      expect(loadCatalogSample().charts.first.notes, isNull);
    });

    test('物量格式錯誤時丟出 FormatException', () {
      for (final notes in [
        '12304',
        [1, 2, 3, 4],
        [1, 2, 3, 0.0, 4],
        [1, 2, 3, null, 4],
        [1, 2, 3, -1, 4],
      ]) {
        expect(
          () => parseCatalog(fixtureWithNotes(notes)),
          throwsFormatException,
        );
      }
    });

    test('內建資料除了剛追加的歌，只有宴譜面缺物量', () {
      final charts = loadBundledCatalogFile().charts;
      final missing = charts.where((chart) => chart.notes == null);
      expect(missing, hasLength(114));
      expect(
        {
          for (final c in missing)
            if (c.type != ChartTypeCode.utage) c.songId,
        },
        {"What's up? Pop!"},
      );
      expect(charts.length - missing.length, 7372);
    });
  });

  group('fixture', () {
    final catalog = loadCatalogSample();

    test('基本欄位', () {
      expect(catalog.formatVersion, catalogFormatVersion);
      expect(catalog.dataVersion, startsWith('2026-12-11+'));
      expect(catalog.sourceDate, '2026-12-11');
      expect(catalog.versions, hasLength(28));
      expect(catalog.versions.first.name, 'maimai');
      expect(catalog.versions.first.abbr, 'maimai (真)');
      expect(catalog.versions.last.name, 'MAGiCAL');
      expect(catalog.versions.last.releaseDate, '2026-09-17');
      expect(catalog.songs, hasLength(16));

      final link = catalog.songs.firstWhere((s) => s.id == 'Link');
      expect(link.title, 'Link');
      expect(link.category, 'maimai');
      expect(link.bpm, 132);
      expect(link.versionId, versionIdOf(catalog, 'maimai PLUS'));
      expect(link.releaseDate, '2013-03-14');
      expect(link.isLocked, isFalse);
      expect(link.comment, isNull);
      final link2 = catalog.songs.firstWhere(
        (s) => s.id == 'Link（niconico＆ボーカロイド）',
      );
      expect(link2.title, 'Link');
      expect(link2.category, 'niconico＆ボーカロイド');
    });

    test('宴不在檔案裡', () {
      expect(catalog.songs.any((s) => s.isUtage), isFalse);
      expect(catalog.songs.any((s) => s.category == '宴会場'), isFalse);
      expect(catalog.charts.any((c) => c.type == ChartTypeCode.utage), isFalse);
      // 不是宴的 Love You 還在
      expect(catalog.songs.where((s) => s.title == 'Love You'), hasLength(1));
    });

    test('全形空白標題不 trim', () {
      final s = catalog.songs.firstWhere((s) => s.id == '\u3000');
      expect(s.title, '\u3000');
    });

    test('定數：null 表示沒有真正的定數', () {
      final basic = chartOf(catalog, 'Link', 'std', 'basic');
      expect(basic.levelJp, '6');
      expect(basic.constantJp, isNull);
      expect(basic.constantIntl, isNull);
      expect(chartOf(catalog, 'Link', 'std', 'remaster').constantJp, 13.5);
    });

    test('國際版的值', () {
      final w = chartOf(catalog, 'ワードワードワード', 'dx', 'master');
      expect((w.levelJp, w.constantJp), ('13+', 13.7));
      expect((w.levelIntl, w.constantIntl), ('13', 13.4));

      // 沒有覆寫：兩邊一樣
      final e = chartOf(catalog, 'ワードワードワード', 'dx', 'expert');
      expect((e.levelIntl, e.constantIntl), ('9+', 9.9));

      // 只覆寫了等級、上游沒給國際版定數：國際版存 null
      final love = chartOf(catalog, 'Love You', 'std', 'advanced');
      expect((love.levelJp, love.constantJp), ('7', 7.5));
      expect((love.levelIntl, love.constantIntl), ('6', null));

      // 只有定數不同
      final saika = chartOf(catalog, 'Saika', 'dx', 'master');
      expect((saika.levelJp, saika.constantJp), ('12+', 12.6));
      expect((saika.levelIntl, saika.constantIntl), ('12+', 12.7));
    });

    test('版本與收錄', () {
      final t = chartOf(catalog, '全世界共通リズム感テスト', 'std', 'master');
      expect(t.inJp, isFalse);
      expect(t.inIntl, isTrue);
      expect(t.versionJpId, versionIdOf(catalog, 'ORANGE PLUS'));
      expect(t.versionIntlId, versionIdOf(catalog, 'Splash'));

      final m = chartOf(catalog, '魔法仕掛けのファンタジア', 'dx', 'master');
      expect(m.versionJpId, versionIdOf(catalog, 'MAGiCAL'));
      expect(m.versionIntlId, versionIdOf(catalog, 'CiRCLE PLUS'));

      final only = chartOf(catalog, '物語はここから', 'dx', 'master');
      expect(only.inJp, isTrue);
      expect(only.inIntl, isFalse);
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
      // MAGiCAL（國際版是 CiRCLE PLUS）
      expect(master('魔法仕掛けのファンタジア').isNewJp, isTrue);
      expect(master('魔法仕掛けのファンタジア').isNewIntl, isTrue);
      // PRiSM PLUS：兩邊都是舊曲
      expect(master('Fraq').isNewIntl, isFalse);
      expect(master('Fraq').isNewJp, isFalse);
    });

    test('新曲旗標用檔案的 currentVersion，不是從譜面算', () {
      final json = loadCatalogSampleJson();
      final prism = versionIdOf(catalog, 'PRiSM PLUS');
      json['currentVersion'] = {'jp': prism, 'intl': prism};
      final c = parseCatalog(json);
      expect(c.currentVersionIntl, prism);
      expect(chartOf(c, 'Fraq', 'dx', 'master').isNewIntl, isTrue);
      expect(chartOf(c, 'KNØCK ØUT!!', 'dx', 'master').isNewIntl, isTrue);
      expect(chartOf(c, 'CiRCLE CAMPAiGN', 'dx', 'master').isNewJp, isTrue);
      expect(chartOf(c, 'TRUST', 'std', 'master').isNewJp, isFalse);
    });

    test('兩區都下架的譜面：in_jp／in_intl 都是 false，但還是會匯入', () {
      final c = chartOf(catalog, '君の知らない物語', 'std', 'master');
      expect(c.inJp, isFalse);
      expect(c.inIntl, isFalse);
      expect(c.constantJp, isNull);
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

    test('currentVersionOf 和檔案裡的值一致', () {
      expect(
        currentVersionOf(catalog.charts, intl: false),
        catalog.currentVersionJp,
      );
      expect(
        currentVersionOf(catalog.charts, intl: true),
        catalog.currentVersionIntl,
      );
    });

    test('忽略不認得的欄位', () {
      final json = loadCatalogSampleJson();
      json['somethingNew'] = {'x': 1};
      final songs = [
        for (final s in json['songs']! as List)
          {...(s as Map), 'romaji': 'xxx'},
      ];
      json['songs'] = songs;
      final c = parseCatalog(json);
      expect(c.songs, hasLength(16));
      expect(c.charts, hasLength(catalog.charts.length));
    });
  });

  group('格式錯誤', () {
    test('formatVersion 不是 1 丟 UnsupportedCatalogFormatException', () {
      final json = loadCatalogSampleJson()..['formatVersion'] = 2;
      expect(
        () => parseCatalog(json),
        throwsA(
          isA<UnsupportedCatalogFormatException>().having(
            (e) => e.formatVersion,
            'formatVersion',
            2,
          ),
        ),
      );
      // 是 FormatException 的子類別，呼叫端可以一起接
      expect(() => parseCatalog(json), throwsFormatException);
    });

    test('formatVersion 不是 1 時，就算其他內容完全看不懂也是格式版本錯誤', () {
      expect(
        () => parseCatalog({'formatVersion': 2, 'songs': 'x'}),
        throwsA(isA<UnsupportedCatalogFormatException>()),
      );
    });

    test('其他格式錯誤丟 FormatException', () {
      expect(() => parseCatalog([]), throwsFormatException);
      // 沒有 formatVersion（例如舊的 data.json）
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

      Map<String, Object?> withFirstChart(Object? Function(Map c) edit) {
        final json = loadCatalogSampleJson();
        final song = (json['songs']! as List).first as Map;
        final chart = (song['charts'] as List).first as Map;
        edit(chart);
        return json;
      }

      expect(
        () => parseCatalog(withFirstChart((c) => c['type'] = 'utage')),
        throwsFormatException,
      );
      expect(
        () => parseCatalog(withFirstChart((c) => c['jp'] = ['13', 13.0, 0])),
        throwsFormatException,
      );
      expect(
        () => parseCatalog(
          withFirstChart((c) => c['intl'] = ['13', 13.0, 99, true]),
        ),
        throwsFormatException,
      );

      final dup = loadCatalogSampleJson();
      final songs = dup['songs']! as List;
      songs.add(songs.first);
      expect(() => parseCatalog(dup), throwsFormatException);
    });
  });

  test('內建的完整資料（assets/catalog.json）', () {
    final catalog = loadBundledCatalogFile();

    expect(catalog.formatVersion, catalogFormatVersion);
    expect(catalog.dataVersion, '2026-12-25+bdbc1b0bb8b9');
    expect(catalog.sourceDate, '2026-12-25');

    // data.json 2026-12-25：含宴 1826 首、7486 譜面
    expect(catalog.songs, hasLength(1826));
    expect(catalog.charts, hasLength(7486));
    expect(
      catalog.charts.map((c) => (c.songId, c.type, c.difficulty)).toSet(),
      hasLength(catalog.charts.length),
    );
    final utage = catalog.charts.where((c) => c.type == ChartTypeCode.utage);
    final buddies = catalog.songs
        .where((s) => s.isUtage && (s.comment?.contains('バディ') ?? false))
        .map((s) => s.id)
        .toSet();
    expect(catalog.songs.where((s) => s.isUtage), hasLength(109));
    expect(utage.where((c) => c.inJp), hasLength(100));
    expect(utage.where((c) => c.inIntl), hasLength(91));
    expect(
      utage.where((c) => c.inIntl && buddies.contains(c.songId)),
      hasLength(22),
    );
    expect(
      catalog.songs.where((s) => s.title == 'Link').map((s) => s.id),
      unorderedEquals(['Link', 'Link（niconico＆ボーカロイド）']),
    );
    expect(catalog.songs.where((s) => s.title == '\u3000'), hasLength(1));

    expect(catalog.currentVersionJp, versionIdOf(catalog, 'MAGiCAL'));
    expect(catalog.currentVersionIntl, versionIdOf(catalog, 'CiRCLE PLUS'));
    expect(
      currentVersionOf(catalog.charts, intl: false),
      catalog.currentVersionJp,
    );
    expect(
      currentVersionOf(catalog.charts, intl: true),
      catalog.currentVersionIntl,
    );

    final intl = catalog.charts.where((c) => c.inIntl).toList();
    expect(intl, hasLength(6219));
    expect(intl.where((c) => c.isNewIntl), hasLength(570));
    final jp = catalog.charts.where((c) => c.inJp).toList();
    expect(jp, hasLength(6657));
    expect(jp.where((c) => c.isNewJp), hasLength(501));

    // 可玩的 Lv7 以上譜面都有定數，除了日版剛追加、上游還沒給的
    final missingJp = <(String, String)>{};
    double levelValue(String l) =>
        double.parse(l.replaceAll('+', '')) + (l.endsWith('+') ? 0.6 : 0);
    for (final c in catalog.charts) {
      if (c.type == ChartTypeCode.utage) {
        expect(
          (c.difficulty, c.constantJp, c.constantIntl, c.isNewIntl, c.isNewJp),
          ('utage', null, null, false, false),
        );
        continue;
      }
      if (c.inJp && levelValue(c.levelJp) >= 7 && c.constantJp == null) {
        missingJp.add((c.songId, c.difficulty));
      }
      if (c.inIntl && levelValue(c.levelIntl) >= 7) {
        expect(
          c.constantIntl,
          isNotNull,
          reason: '${c.songId} ${c.difficulty}',
        );
      }
    }
    expect(missingJp, {
      ('Lunatic Vibes (Reku Mochizuki Remix)', 'advanced'),
      ('Colorfull:Encounter (K-forest Remix)', 'advanced'),
      ('Colorfull:Encounter (K-forest Remix)', 'expert'),
    });
    expect(catalog.charts.every((c) => c.versionJpId != null), isTrue);
    expect(catalog.charts.every((c) => c.versionIntlId != null), isTrue);
  });
}
