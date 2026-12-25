// B50 圖片的版面，用真字型（Roboto）量：格數、內容、沒有截斷或互相壓到、輸出固定。
//
// 想看實際的圖：設環境變數 B50_TEST_PNG=<要存的檔案> 再跑這個檔案。要連官方圖片一起看，
// 再設 B50_TEST_IMAGES=<資料夾>，裡面放 icon.png、course.png、rating.png。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_view.dart';
import 'package:mai_app/features/b50_image/b50_painter.dart';
import 'package:mai_app/features/b50_image/b50_renderer.dart';
import 'package:material_ui/material_ui.dart';

import '../support/b50_fixture.dart';
import '../support/real_fonts.dart';

typedef _Official = ({ui.Image icon, ui.Image course, ui.Image rating});

B50ImageData _data({
  B50? b50,
  String? name = 'ＴＥＳＴＮＡＭＥ',
  _Official? official,
  Map<String, ChartVersion> versions = const {},
}) => B50ImageData(
  playerName: name,
  regionLabel: NetRegion.intl.label,
  b50: b50 ?? fakeB50(),
  createdAt: DateTime(2026, 1, 2, 3, 4, 5),
  versionsByChartId: versions,
  icon: official?.icon,
  courseRank: official?.course,
  ratingBase: official?.rating,
);

/// 畫一次，回傳所有文字
List<B50ImageText> _texts(B50ImageData data) {
  final texts = <B50ImageText>[];
  final recorder = ui.PictureRecorder();
  paintB50Image(Canvas(recorder), data, onText: texts.add);
  recorder.endRecording().dispose();
  return texts;
}

List<String> _strings(B50ImageData data) => [
  for (final t in _texts(data)) t.text,
];

Future<ui.Image> _solid(Color color, int width, int height) async {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawColor(color, BlendMode.src);
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  picture.dispose();
  return image;
}

/// 封面中間偏上的顏色（中間是色塊的首字）
Future<List<Color>> _coverColors(Uint8List png, List<int> cells) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  final data = (await image.toByteData())!;
  Color at(double x, double y) {
    final offset =
        ((y * b50ImageScale).round() * image.width +
            (x * b50ImageScale).round()) *
        4;
    return Color.fromARGB(
      data.getUint8(offset + 3),
      data.getUint8(offset),
      data.getUint8(offset + 1),
      data.getUint8(offset + 2),
    );
  }

  final colors = [
    // 舊曲第一列，在名次下方、漸層開始前取樣。
    for (final i in cells) at(32 + i * (b50CoverSize + 12) + 16, 841),
  ];
  image.dispose();
  codec.dispose();
  return colors;
}

void main() {
  setUpAll(loadRoboto);

  test('50 首：每格的內容都在，只有太長的曲名會截斷', () {
    final data = _data();
    final b50 = data.b50;
    expect((b50.old.length, b50.fresh.length), (35, 15));
    final texts = _texts(data);
    final strings = [for (final t in texts) t.text];

    expect(strings, contains('ＴＥＳＴＮＡＭＥ'));
    expect(strings, contains('2026/01/02 03:04:05 · 國際版'));
    expect(strings, contains('${b50.total}'));
    expect(strings, isNot(contains('舊曲 ${b50.oldTotal} ＋ 新曲 ${b50.newTotal}')));
    expect(strings, isNot(contains('mai-app')));
    expect(strings.indexOf('新曲 B15'), lessThan(strings.indexOf('舊曲 B35')));
    for (final (title, total, count) in [
      ('舊曲 B35', b50.oldTotal, 35),
      ('新曲 B15', b50.newTotal, 15),
    ]) {
      final heading = texts.singleWhere((t) => t.text == title);
      final subtotal = texts.singleWhere(
        (t) => t.text == formatB50Subtotal(total, count),
      );
      expect(subtotal.rect.left, greaterThan(heading.rect.right));
      expect(subtotal.rect.right, closeTo(b50ImageWidth - 32, 1));
    }
    for (final r in [...b50.old, ...b50.fresh]) {
      expect(strings, contains(r.chart.title));
      expect(strings, contains('${r.rating}'));
      expect(strings, contains('${r.achievement.toStringAsFixed(4)}%'));
      expect(strings, contains(r.rank));
      expect(strings, contains(r.chart.type.label));
      expect(strings, contains(r.chart.constantLabel));
      if (r.combo != ComboMark.none) expect(strings, contains(r.combo.label));
    }
    // 名次各自從 1 開始
    for (var i = 1; i <= 35; i++) {
      expect(strings.where((s) => s == '#$i'), hasLength(i <= 15 ? 2 : 1));
    }
    expect(
      {
        for (final t in texts)
          if (t.truncated) t.text,
      },
      {longFullWidthTitle, longHalfWidthTitle},
    );
  });

  test('沒有定數：顯示等級並標「暫定」', () {
    final strings = _strings(_data());
    expect(strings.where((s) => s == '暫定'), hasLength(1));
    expect(strings.where((s) => s == '14+'), hasLength(1));
  });

  void expectNoOverlap(List<B50ImageText> texts) {
    for (final (i, a) in texts.indexed) {
      expect(a.rect.left, greaterThanOrEqualTo(30));
      expect(a.rect.right, lessThanOrEqualTo(b50ImageWidth - 30));
      expect(a.rect.bottom, lessThanOrEqualTo(b50ImageHeight));
      for (final b in texts.skip(i + 1)) {
        // 行高有留白，上下只比字實際佔的中間部分
        final ra = Rect.fromLTRB(
          a.rect.left,
          a.rect.top + a.rect.height * 0.25,
          a.rect.right,
          a.rect.bottom - a.rect.height * 0.25,
        );
        final rb = Rect.fromLTRB(
          b.rect.left,
          b.rect.top + b.rect.height * 0.25,
          b.rect.right,
          b.rect.bottom - b.rect.height * 0.25,
        );
        expect(ra.overlaps(rb), isFalse, reason: '${a.text} / ${b.text}');
      }
    }
  }

  test('文字不互相重疊、不超出圖片', () => expectNoOverlap(_texts(_data())));

  testWidgets('有官方圖片：總分一格一個數字，文字不重疊', (tester) async {
    await tester.runAsync(() async {
      final official = (
        icon: await _solid(const Color(0xff12ab34), 112, 112),
        course: await _solid(Colors.purple, 175, 70),
        rating: await _solid(Colors.grey, 296, 86),
      );
      final data = _data(name: 'ＷＷＷＷＷＷＷＷＷＷＷＷ', official: official);
      final texts = _texts(data);
      expectNoOverlap(texts);
      final strings = [for (final t in texts) t.text];
      expect(strings, isNot(contains('${data.b50.total}')));
      final digits = '${data.b50.total}'.split('');
      final first = strings.indexOf(digits.first);
      expect(strings.sublist(first, first + digits.length), digits);
      final name = texts.singleWhere((t) => t.text == data.playerName).rect;
      expect(name.left, greaterThan(32 + 68));

      // 大頭貼真的畫上去了
      final codec = await ui.instantiateImageCodec(
        await renderB50Png(data, {}),
      );
      final image = (await codec.getNextFrame()).image;
      final pixels = (await image.toByteData())!;
      final offset = (70 * 2 * image.width + 66 * 2) * 4;
      expect(pixels.getUint32(offset), 0x12ab34ff);
      image.dispose();
      codec.dispose();
      official.icon.dispose();
      official.course.dispose();
      official.rating.dispose();
    });
  });

  test('不滿 50 首、沒有新曲：位置不變，其他格空著', () {
    final data = _data(b50: fakeB50(old: 3, fresh: 0));
    final strings = _strings(data);
    expect(strings, contains(formatB50Subtotal(data.b50.oldTotal, 3)));
    expect(strings, contains('-'));
    expect(strings.first, '2026/01/02 03:04:05 · 國際版');
    expect(strings.where((s) => s.startsWith('#')), ['#1', '#2', '#3']);

    Rect title(B50ImageData d) =>
        _texts(d).firstWhere((t) => t.text == '新曲 B15').rect;
    expect(title(data), title(_data()));
  });

  test('新曲版本按 ID 排列，只有查到版本的格子才有標籤', () {
    final b50 = fakeB50();
    const previous = (id: 20, name: '測試前版');
    const current = (id: 21, name: '測試本版');
    final data = _data(
      b50: b50,
      versions: {
        b50.fresh[1].chart.id: current,
        b50.fresh[0].chart.id: previous,
      },
    );
    final texts = _texts(data);
    expect(texts.first.text, endsWith(' · 新曲 測試前版 / 測試本版'));
    final labels = [
      for (final t in texts)
        if (t.text == previous.name || t.text == current.name) t,
    ];
    expect(labels.map((t) => t.text), [previous.name, current.name]);
    expect(labels[0].rect.center.dy, labels[1].rect.center.dy);
    final titles = {
      for (final r in [...b50.fresh, ...b50.old]) r.chart.title,
    };
    expect(
      [
        for (final t in texts)
          if (titles.contains(t.text)) t.rect,
      ],
      [
        for (final t in _texts(_data(b50: b50)))
          if (titles.contains(t.text)) t.rect,
      ],
    );
  });

  test('隱藏名稱：圖上沒有名稱', () {
    final strings = _strings(_data(name: null));
    expect(strings.join(), isNot(contains('ＴＥＳＴＮＡＭＥ')));
    expect(strings, contains('B50'));
  });

  test('很長的名稱縮小到放得下，不碰到總分', () {
    const name = 'ＷＷＷＷＷＷＷＷＷＷＷＷＷＷＷＷ';
    final rect = _texts(_data(name: name))
        .firstWhere((t) => t.text == name)
        .rect;
    expect(rect.width, lessThanOrEqualTo(600));
  });

  test('檔名有區域和時間，沒有玩家名稱', () {
    expect(
      b50ImageFileName(NetRegion.jp, DateTime(2026, 1, 2, 3, 4, 5)),
      'mai-app_B50_jp_20260102_030405.png',
    );
  });

  testWidgets('PNG：尺寸固定，字級、螢幕寬度、語系都不影響內容', (tester) async {
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final outputs = <Uint8List>[];
    for (final (width, scale, bold) in [
      (2160.0, 1.0, false),
      (720.0, 1.3, true),
    ]) {
      tester.view.physicalSize = Size(width, 2000);
      tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..localeTestValue = Locale(bold ? 'ja' : 'en')
        ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          boldText: bold,
        );
      await tester.pumpWidget(const SizedBox());
      outputs.add((await tester.runAsync(() => renderB50Png(_data(), {})))!);
    }
    expect(listEquals(outputs[0], outputs[1]), isTrue);

    // PNG 檔頭裡的寬高
    final header = ByteData.sublistView(outputs[0]);
    final size = (header.getUint32(16), header.getUint32(20));
    expect(size, (2400, (b50ImageHeight * 2).round()));
    expect(size.$2, lessThanOrEqualTo(4096));
    expect(outputs[0].length, lessThan(10 * 1024 * 1024));
  });

  testWidgets('有封面的畫封面（非正方形取中間），缺的畫色塊', (tester) async {
    await tester.runAsync(() async {
      const cover = Color(0xff12ab34);
      final b50 = fakeB50();
      final names = [for (final r in b50.old) r.chart.imageName!];
      final image = await _solid(cover, 160, 160);
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawColor(Colors.red, BlendMode.src)
        ..drawRect(
          const Rect.fromLTWH(80, 0, 140, 100),
          Paint()..color = cover,
        );
      final picture = recorder.endRecording();
      final wide = await picture.toImage(300, 100);
      picture.dispose();
      final colors = await _coverColors(
        await renderB50Png(_data(b50: b50), {names[0]: image, names[2]: wide}),
        [0, 1, 2],
      );
      image.dispose();
      wide.dispose();
      expect(colors[0], cover);
      expect(colors[1], MaiColors.dark.jacketFor(b50.old[1].chart.title));
      expect(colors[2], cover);
    });
  });

  // 平常不跑，見檔案開頭
  final path = Platform.environment['B50_TEST_PNG'];
  if (path == null) return;
  testWidgets('存一張圖來看', (tester) async {
    await tester.runAsync(() async {
      final covers = {
        // 一部分有封面、一部分是色塊
        for (var i = 0; i < 50; i += 3)
          b50CoverName(i): await _solid(
            Colors.primaries[i % Colors.primaries.length],
            190,
            190,
          ),
      };
      final dir = Platform.environment['B50_TEST_IMAGES'];
      Future<ui.Image> load(String name) async =>
          (await decodePlayerImage(File('$dir/$name.png').readAsBytesSync()))!;
      final official = dir == null
          ? null
          : (
              icon: await load('icon'),
              course: await load('course'),
              rating: await load('rating'),
            );
      File(
        path,
      ).writeAsBytesSync(await renderB50Png(_data(official: official), covers));
      for (final image in covers.values) {
        image.dispose();
      }
    });
  });
}
