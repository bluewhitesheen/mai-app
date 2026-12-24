import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/play_stats.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 12);
  DateTime ago({int days = 0, int minutes = 0, int seconds = 0}) =>
      now.subtract(Duration(days: days, minutes: minutes, seconds: seconds));

  PlayStatsSong song(
    String id, {
    String type = 'dx',
    double achievement = 100,
    double constant = 13,
    bool b50 = false,
    DateTime? play,
    DateTime? official,
    DateTime? fetched,
    bool changed = false,
    DateTime? skipped,
  }) => PlayStatsSong(
    songId: id,
    type: type,
    achievement: achievement,
    constant: constant,
    inB50: b50,
    latestPlays: {'master': ?play},
    officialLastPlayed: {'master': ?official},
    fetchedAt: fetched,
    scoreChanged: changed,
    skippedAt: skipped,
  );

  List<String> order(List<PlayStatsSong> songs) => [
    for (final s in planPlayStats(songs, now: now).targets) s.songId,
  ];

  /// 每種傳入順序結果都一樣。
  void expectOrder(List<PlayStatsSong> songs, List<String> expected) {
    expect(order(songs), expected);
    expect(order(songs.reversed.toList()), expected);
    expect(order([...songs.skip(1), songs.first]), expected);
  }

  test('先又玩過的，再從沒抓過的；抓過又沒再玩的不抓', () {
    expectOrder(
      [
        song('new'),
        song('new-b50', b50: true),
        song('changed', fetched: ago(days: 3), changed: true),
        song(
          'played',
          fetched: ago(days: 3),
          official: ago(days: 4),
          play: ago(days: 1),
        ),
        song(
          'fresh',
          b50: true,
          fetched: ago(days: 1),
          official: ago(days: 2),
          play: ago(days: 2, minutes: 8),
        ),
      ],
      ['played', 'changed', 'new-b50', 'new'],
    );
  });

  test('同一組：B50 → 最近遊玩 → 達成率 → 定數 → 名稱、類型', () {
    expectOrder(
      [
        song('z-b50', b50: true, achievement: 80),
        song('recent', play: ago(days: 1), achievement: 80),
        song('older', play: ago(days: 2), achievement: 101),
        song('a', achievement: 100.5, constant: 12),
        song('b', achievement: 100, constant: 14.5),
        song('c', achievement: 100, constant: 13),
        song('d', achievement: 100, constant: 13),
      ],
      ['z-b50', 'recent', 'older', 'a', 'b', 'c', 'd'],
    );
    final both = [song('x', type: 'std'), song('x')];
    for (final songs in [both, both.reversed.toList()]) {
      expect(planPlayStats(songs, now: now).targets.map((s) => s.type), [
        'dx',
        'std',
      ]);
    }
  });

  group('又玩過', () {
    bool again({
      DateTime? play,
      DateTime? official,
      required DateTime fetched,
    }) =>
        song('s', play: play, official: official, fetched: fetched).playedAgain;

    test('跟官方時間比，不是跟查詢時間比', () {
      // 玩完馬上查，官方還沒更新：查詢比遊玩晚，還是要再抓
      expect(
        again(
          play: ago(minutes: 10),
          official: ago(days: 5),
          fetched: ago(minutes: 5),
        ),
        isTrue,
      );
      // 官方是整道結束的時間，比遊玩紀錄晚幾分鐘
      expect(
        again(
          play: ago(minutes: 18),
          official: ago(minutes: 10),
          fetched: ago(minutes: 5),
        ),
        isFalse,
      );
    });

    test('官方只到分：同一分鐘不算又玩過，下一分鐘才算', () {
      final official = DateTime.utc(2026, 12, 23, 11, 57);
      DateTime at(int minute, int second) =>
          DateTime.utc(2026, 12, 23, 11, minute, second);
      for (final (play, expected) in [
        (at(57, 0), false),
        (at(57, 59), false),
        (at(58, 0), true),
      ]) {
        expect(
          again(play: play, official: official, fetched: ago(minutes: 5)),
          expected,
          reason: '$play',
        );
        // 裝置時區的時間也一樣
        expect(
          again(
            play: play.toLocal(),
            official: official.toLocal(),
            fetched: ago(minutes: 5),
          ),
          expected,
        );
      }
    });

    test('查詢時官方沒列出、之後玩了新的難度', () {
      final s = PlayStatsSong(
        songId: 's',
        type: 'dx',
        achievement: 100,
        latestPlays: {'master': ago(days: 5), 'expert': ago(minutes: 30)},
        officialLastPlayed: {'master': ago(days: 5)},
        fetchedAt: ago(days: 2),
      );
      expect(s.playedAgain, isTrue);
    });

    test('隔了一天以上再查，官方還是舊的：不再每次重抓', () {
      final play = ago(days: 3);
      expect(
        again(play: play, official: ago(days: 9), fetched: ago(days: 1)),
        isFalse,
      );
      expect(again(play: play, fetched: ago(days: 1)), isFalse);
    });

    test('從沒查過的不算', () {
      expect(song('s', play: now, changed: true).playedAgain, isFalse);
    });
  });

  test('跳過的：7 天內不抓、只算數量；滿 7 天放到最後', () {
    final songs = [
      song('just', skipped: ago(days: 6, minutes: 1439), b50: true),
      song('retry', skipped: ago(days: 7), b50: true),
      song(
        'retry-again',
        skipped: ago(days: 8),
        fetched: ago(days: 9),
        changed: true,
      ),
      song('new'),
    ];
    expectOrder(songs, ['new', 'retry', 'retry-again']);
    expect(planPlayStats(songs, now: now).skippedCount, 1);
  });

  test('跳過過、但已經不用抓的不算在跳過裡', () {
    final plan = planPlayStats([
      song('ok', fetched: ago(days: 1), skipped: ago(days: 1)),
    ], now: now);
    expect((plan.targets.length, plan.skippedCount), (0, 0));
  });

  test('沒有歌：是空的', () {
    expect(order([]), isEmpty);
  });
}
