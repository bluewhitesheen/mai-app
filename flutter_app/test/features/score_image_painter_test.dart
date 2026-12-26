import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/app/theme.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/image_rendering/image_canvas.dart';
import 'package:mai_app/features/score_image/score_image_data.dart';
import 'package:mai_app/features/score_image/score_image_layout.dart';
import 'package:mai_app/features/score_image/score_image_painter.dart';
import 'package:mai_app/features/score_image/score_image_renderer.dart';
import 'package:material_ui/material_ui.dart';

import '../support/real_fonts.dart';

ScoreImageData _dataFor(Set<Difficulty> difficulties) => (
  range: (from: 130, to: 135),
  region: NetRegion.intl,
  difficulties: difficulties,
  createdAt: DateTime(2026, 12, 26, 15, 30, 45),
);

final _data = _dataFor({Difficulty.expert});

const _comboColors = {
  ComboMark.fc: Color(0xff9bf6b1),
  ComboMark.fcPlus: Color(0xff1ba660),
  ComboMark.ap: Color(0xffffa4aa),
  ComboMark.apPlus: Color(0xffd7354b),
};

const _difficultyLabels = ['BSC', 'ADV', 'EXP', 'MAS', 'ReM'];

Chart _chart(int index, Difficulty difficulty) => Chart(
  id: '$index',
  title: '封面測試 $index',
  imageName: index == 4 ? null : 'jacket.png',
  type: index.isEven ? ChartType.dx : ChartType.std,
  difficulty: difficulty,
  constant: 13.5,
  isNew: false,
);

ScoreImageLayout _layout(
  int count, {
  bool played = false,
  List<Difficulty> difficulties = const [Difficulty.expert],
}) {
  final charts = List.generate(
    count,
    (i) => _chart(i, difficulties[i % difficulties.length]),
  );
  final selection = selectScoreImageCharts(
    charts,
    {
      if (played)
        for (final (i, combo) in ComboMark.values.indexed)
          '$i': BestRecord(
            chart: charts[i],
            achievement: 99.9999,
            combo: combo,
          ),
    },
    range: _data.range,
    difficulties: {},
    hideUnplayed: false,
  );
  return paginateScoreImage(selection.sections)!;
}

Future<Color Function(int, int)> _readPixels(
  ui.PictureRecorder recorder,
  int height,
) async {
  final picture = recorder.endRecording();
  final image = await picture.toImage(scoreImageWidth, height);
  picture.dispose();
  final pixels = (await image.toByteData())!;
  image.dispose();
  return (x, y) {
    final rgba = pixels.getUint32((y * scoreImageWidth + x) * 4);
    return Color((rgba >> 8) | ((rgba & 0xff) << 24));
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRoboto);

  test('左框顯示難度，右框顯示 FC／AP，沒有狀態時留空', () async {
    final layout = _layout(
      6,
      played: true,
      difficulties: scoreImageDifficulties,
    );
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(Colors.white, BlendMode.src);
    final picture = recorder.endRecording();
    final jacket = await picture.toImage(160, 160);
    picture.dispose();
    addTearDown(jacket.dispose);
    final texts = <CanvasImageText>[];
    final pageRecorder = ui.PictureRecorder();
    paintScoreImage(
      Canvas(pageRecorder),
      _dataFor({}),
      layout,
      0,
      covers: {'jacket.png': jacket},
      onText: texts.add,
    );
    final pixel = await _readPixels(pageRecorder, layout.pages.single.height);
    final y = layout.pages.single.slices.single.top + scoreImageSectionHeight;
    final cell = layout.cellSize;
    final bg = MaiColors.dark.bg;
    for (final (i, combo) in [...ComboMark.values, ComboMark.none].indexed) {
      final x = scoreImageMargin + i * (cell + scoreImageGap);
      final difficulty = MaiColors.dark.difficulty(
        scoreImageDifficulties[i % scoreImageDifficulties.length],
      );
      final left = i == ComboMark.values.length
          ? Color.alphaBlend(difficulty.withValues(alpha: 0.5), bg)
          : difficulty;
      final right = _comboColors[combo] ?? bg;
      for (final edgeY in [y, y + cell - 1]) {
        expect(pixel(x + cell ~/ 2 - 2, edgeY), isSameColorAs(left));
        expect(pixel(x + cell ~/ 2 + 2, edgeY), right);
      }
      expect(pixel(x + 3, y + cell ~/ 2), isSameColorAs(left));
      expect(pixel(x + cell - 4, y + cell ~/ 2), right);
      expect(pixel(x, y), bg, reason: '左上角沿圓角收邊');
      expect(pixel(x + cell - 1, y + cell - 1), bg, reason: '右下角沿圓角收邊');
      expect(pixel(x + cell ~/ 2, y + cell - 6), bg, reason: '封面和外框有間隔');
    }

    // 純白封面上也看得到白字，從封面中間到下緣逐漸變暗。
    final playedX = scoreImageMargin + 14;
    expect(pixel(playedX, y + cell ~/ 2), Colors.white);
    final lighter = pixel(playedX, y + cell - 34);
    final darker = pixel(playedX, y + cell - 17);
    expect(lighter.r, lessThan(1.0));
    expect(lighter.r, greaterThan(darker.r));
    expect(darker.r, lessThan(0.35));
    expect([
      for (
        var x = scoreImageMargin + cell ~/ 4;
        x < scoreImageMargin + 3 * cell ~/ 4;
        x++
      )
        pixel(x, y + cell - 21),
    ], contains(Colors.white));

    final unplayedX = scoreImageMargin + 5 * (cell + scoreImageGap) + cell ~/ 2;
    final unplayed = pixel(unplayedX, y + cell ~/ 2);
    expect(unplayed.r, unplayed.g);
    expect(unplayed.g, unplayed.b);
    expect(unplayed.r, closeTo(0.6, 0.01));
    expect(pixel(unplayedX, y + cell - 9), unplayed, reason: '未遊玩沒有漸層');

    final cellTexts = texts
        .where((text) => text.rect.center.dy > y)
        .map((t) => t.text);
    expect(cellTexts, [
      'DX',
      '99.99%',
      'STD',
      '99.99%',
      'DX',
      '99.99%',
      'STD',
      '99.99%',
      '封',
      'DX',
      '99.99%',
      'STD',
    ]);
    expect(
      texts.map((t) => t.text),
      containsAll(['成績圖', '13.0～13.5', 'SSS 0 · 遊玩 5 / 6']),
    );
    expect(texts.map((t) => t.text), containsAll(_difficultyLabels));
  });

  test('圖例呈現左右半框，五種難度、地區、條件及頁碼都不重疊', () async {
    final layout = _layout(151, difficulties: scoreImageDifficulties);
    expect(layout.pages, hasLength(2));
    expect(layout.pages.last.slices.single.start, 80);
    final data = _dataFor(scoreImageDifficulties.toSet());
    for (final (i, page) in layout.pages.indexed) {
      final texts = <CanvasImageText>[];
      final recorder = ui.PictureRecorder();
      paintScoreImage(Canvas(recorder), data, layout, i, onText: texts.add);
      final pixel = await _readPixels(recorder, page.height);
      final header = texts
          .where((t) => t.rect.center.dy < scoreImageHeaderHeight)
          .toList();
      final byLabel = {for (final t in header) t.text: t.rect};
      expect(
        byLabel.keys,
        containsAll([
          '成績圖',
          '13.0～13.5',
          '國際版',
          '${i + 1}/2',
          'BSC、ADV、EXP、MAS、ReM',
          '難度（左框）',
          '狀態（右框）',
          ..._difficultyLabels,
          'FC',
          'FC+',
          'AP',
          'AP+',
        ]),
      );
      for (final (index, first) in header.indexed) {
        expect(first.truncated, isFalse, reason: first.text);
        expect(
          const Rect.fromLTRB(28, 28, 1172, 146).contains(first.rect.topLeft),
          isTrue,
        );
        expect(
          const Rect.fromLTRB(
            28,
            28,
            1172,
            146,
          ).contains(first.rect.bottomRight),
          isTrue,
        );
        for (final second in header.skip(index + 1)) {
          expect(
            first.rect.overlaps(second.rect),
            isFalse,
            reason:
                '${first.text} ${first.rect} / ${second.text} ${second.rect}',
          );
        }
      }
      final panel = MaiColors.dark.surface;
      for (final (index, label) in _difficultyLabels.indexed) {
        final x = byLabel[label]!.center.dx.round();
        expect(
          pixel(x - 11, 82),
          MaiColors.dark.difficulty(scoreImageDifficulties[index]),
        );
        expect(pixel(x + 11, 82), panel);
      }
      for (final entry in _comboColors.entries) {
        final x = byLabel[entry.key.label]!.center.dx.round();
        expect(pixel(x - 11, 82), panel);
        expect(pixel(x + 11, 82), entry.value);
      }
    }
  });

  test('圖例只列成績圖上出現的難度，即使篩選還選了其他難度', () {
    final layout = _layout(1);
    final recorder = ui.PictureRecorder();
    final texts = <CanvasImageText>[];
    paintScoreImage(
      Canvas(recorder),
      _dataFor({Difficulty.expert, Difficulty.reMaster}),
      layout,
      0,
      onText: texts.add,
    );
    recorder.endRecording().dispose();
    final labels = texts.map((t) => t.text);
    expect(labels, containsAll(['EXP、ReM', 'EXP', 'FC', 'FC+', 'AP', 'AP+']));
    expect(labels.where(_difficultyLabels.contains), ['EXP']);
  });

  test('續頁有區標題、統計與頁碼；檔名單張不加頁碼', () {
    final layout = _layout(155);
    expect(layout.pages, hasLength(2));
    final recorder = ui.PictureRecorder();
    final texts = <CanvasImageText>[];
    paintScoreImage(Canvas(recorder), _data, layout, 1, onText: texts.add);
    recorder.endRecording().dispose();
    expect(
      texts.map((t) => t.text),
      containsAll(['2/2', '13.5（續）', 'SSS 0 · 遊玩 0 / 155']),
    );
    expect(
      scoreImageFileName(_data, 0, 1),
      'mai-app_score_13.0-13.5_intl_20261226_153045.png',
    );
    expect(
      scoreImageFileName(_data, 0, 2),
      'mai-app_score_13.0-13.5_intl_20261226_153045_1.png',
    );
  });
}
