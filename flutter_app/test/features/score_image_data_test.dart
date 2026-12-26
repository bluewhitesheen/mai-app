import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/score_image/score_image_data.dart';
import 'package:mai_app/features/score_image/score_image_layout.dart';

const _range = (from: 130, to: 135);

Chart _chart(
  String id,
  double? constant, {
  Difficulty difficulty = Difficulty.master,
  ChartType type = ChartType.dx,
}) => Chart(
  id: id,
  title: id,
  type: type,
  difficulty: difficulty,
  constant: constant,
  isNew: false,
  level: '13',
);

ScoreImageSection _section(int constant, int count) => (
  constant: constant,
  total: count,
  played: 0,
  sss: 0,
  entries: List.filled(count, (
    chart: _chart('test', constant / 10),
    record: null,
  )),
);

void main() {
  test('整數、小數、逗號與錯誤原因', () {
    expect(parseScoreConstant('13'), 130);
    expect(parseScoreConstant(' 13,5 '), 135);
    expect(parseScoreConstant('13.0'), 130);
    for (final value in ['13.55', 'NaN', 'Infinity', '1e1', '13,1.0', '-13']) {
      expect(parseScoreConstant(value), isNull, reason: value);
    }
    expect(parseScoreConstant('9' * 50), isNull);
    expect(scoreRangeError(' ', '13'), contains('輸入「從」'));
    expect(scoreRangeError('13', ''), contains('輸入「到」'));
    expect(scoreRangeError('foo', '13'), contains('「從」請輸入數字'));
    expect(scoreRangeError('13', '13.55'), contains('最多一位小數'));
    expect(scoreRangeError('13.5', '13.4'), contains('大於'));
    expect(scoreRangeError('13', '13,0'), isNull);
  });

  test('範圍含兩端，排除宴與暫定，排序穩定且統計保留未遊玩', () {
    final charts = [
      _chart('無紀錄甲', 13.5),
      _chart('同分甲', 13.5),
      _chart('空區', 13.0),
      _chart('同分乙', 13.5),
      _chart('最高', 13.5),
      _chart('差一點', 13.5),
      _chart('無紀錄乙', 13.5),
      _chart('專家', 13.1, difficulty: Difficulty.expert),
      _chart('低於', 12.9),
      _chart('高於', 13.6),
      _chart('暫定', null),
      _chart('宴', 13.0, type: ChartType.utage),
      _chart('宴難度', 13.0, difficulty: Difficulty.utage),
    ];
    final records = {
      for (final (i, score) in [
        (1, 100.0),
        (3, 100.0),
        (4, 100.5),
        (5, 99.9999),
      ])
        charts[i].id: BestRecord(chart: charts[i], achievement: score),
    };
    final all = selectScoreImageCharts(
      charts,
      records,
      range: _range,
      difficulties: {},
      hideUnplayed: false,
    );
    expect((all.total, all.played), (8, 4));
    expect(all.sections.map((s) => s.constant), [135, 131, 130]);
    final high = all.sections.first;
    expect((high.sss, high.played, high.total), (3, 4, 6));
    expect(high.entries.map((e) => e.chart.id), [
      '最高',
      '同分甲',
      '同分乙',
      '差一點',
      '無紀錄甲',
      '無紀錄乙',
    ]);
    final hidden = selectScoreImageCharts(
      charts,
      records,
      range: _range,
      difficulties: {},
      hideUnplayed: true,
    );
    expect((hidden.total, hidden.played, hidden.sections.length), (8, 4, 1));
    expect(
      (hidden.sections.single.total, hidden.sections.single.entries.length),
      (6, 4),
    );
    final difficulties = selectScoreImageCharts(
      charts,
      records,
      range: _range,
      difficulties: {Difficulty.expert, Difficulty.reMaster},
      hideUnplayed: false,
    );
    expect(difficulties.sections.single.entries.single.chart.id, '專家');
  });

  test('達成率捨去，精確落在百分位的值不會少一位', () {
    for (final (value, label) in [
      (99.05, '99.05%'),
      (99.0599, '99.05%'),
      (99.9999, '99.99%'),
      (100.0, '100.00%'),
      (100.5599, '100.55%'),
      (0.0099, '0.00%'),
    ]) {
      expect(scoreAchievementLabel(value), label);
    }
  });

  test('頁高依內容，標題跟著列走，跨頁從完整的一列開始', () {
    final sections = [_section(135, 150), _section(134, 200), _section(130, 9)];
    final layout = paginateScoreImage(sections)!;
    expect((layout.columns, layout.scale, layout.pages.length), (10, 2.0, 3));
    final nextStarts = <int, int>{};
    for (final page in layout.pages) {
      expect((page.height * layout.scale).round(), lessThanOrEqualTo(4096));
      expect((scoreImageWidth * layout.scale).round(), lessThanOrEqualTo(4096));
      var top = scoreImageHeaderHeight;
      for (final slice in page.slices) {
        expect(slice.start, nextStarts[slice.section.constant] ?? 0);
        expect(slice.start % layout.columns, 0);
        expect(slice.end, greaterThan(slice.start));
        if (slice.end != slice.section.entries.length) {
          expect(slice.end % layout.columns, 0);
        }
        expect(slice.top, top);
        final rows =
            (slice.end - slice.start + layout.columns - 1) ~/ layout.columns;
        top +=
            scoreImageSectionHeight + rows * (layout.cellSize + scoreImageGap);
        nextStarts[slice.section.constant] = slice.end;
      }
      expect(page.height, top + scoreImageMargin);
    }
    expect(nextStarts, {135: 150, 134: 200, 130: 9});
    expect(layout.pages.last.slices.first.start, greaterThan(0));
  });

  test('多張時長度接近，最多差一列加一個標題', () {
    for (final (counts, pages) in [
      ([36, 71, 77, 80, 30, 70], 3),
      ([51, 115, 117, 121, 43, 90], 3),
      ([200, 5], 2),
      ([151], 2),
    ]) {
      final layout = paginateScoreImage([
        for (final (i, count) in counts.indexed) _section(135 - i, count),
      ])!;
      expect(layout.pages, hasLength(pages), reason: '$counts');
      final heights = [for (final page in layout.pages) page.height]..sort();
      expect(
        heights.last - heights.first,
        lessThanOrEqualTo(
          layout.cellSize + scoreImageGap + scoreImageSectionHeight,
        ),
        reason: '$counts $heights',
      );
    }
  });

  test('依序降低倍率，再增加欄數；超過三張就不產生', () {
    for (final (count, columns, scale) in [
      (450, 10, 2.0),
      (490, 10, 1.5),
      (700, 10, 1.0),
      (1000, 12, 1.0),
      (1500, 14, 1.0),
    ]) {
      final layout = paginateScoreImage([_section(130, count)])!;
      expect(
        (layout.columns, layout.scale),
        (columns, scale),
        reason: '$count',
      );
      expect(layout.pages.length, lessThanOrEqualTo(3));
    }
    expect(paginateScoreImage([_section(130, 2000)]), isNull);
    expect(paginateScoreImage([]), isNull);
  });
}
