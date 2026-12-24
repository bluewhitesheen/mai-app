// 抓遊玩次數測試用的假官網：不碰網路、不真的等。曲名、次數、時間、idx 都是編的。
import 'package:mai_app/data/net/net_client.dart';
import 'package:mai_app/data/net/net_music_detail_parser.dart';
import 'package:mai_app/data/net/net_music_detail_source.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';

/// 假的時鐘：[wait] 不真的等，只把時間往前撥。
class FakeClock {
  FakeClock(this.time);

  DateTime time;
  final List<Duration> waits = [];

  DateTime now() => time;

  Future<void> wait(Duration d) async {
    waits.add(d);
    time = time.add(d);
  }
}

/// 假的單曲頁：[idx] 是 `idx:<曲名>|<類別>|<類型>`（[listRow] 給的），照它回那首歌。
class FakeMusicDetailSource implements NetMusicDetailSource {
  FakeMusicDetailSource({this.clock, this.requestTime = Duration.zero});

  final FakeClock? clock;

  /// 每個請求花多久（撥 [clock]）。
  final Duration requestTime;

  /// 每個請求一筆：`list <genre> <diff>` 或 `detail <曲名>|<類別>|<類型>`。
  final List<String> requests = [];

  /// 清單頁的內容。
  List<NetRecord> Function(NetRecordPageSpec spec) list = (_) => const [];

  /// 單曲頁；回 null 就照 idx 回一頁 MASTER 玩過 [playCount] 次的。可以丟例外。
  Future<NetMusicDetail?> Function(String song)? detail;

  int playCount = 5;

  /// 官方的最後遊玩時間。
  DateTime lastPlayedAt = DateTime.utc(2026, 12, 20, 12);
  int closed = 0;

  Iterable<String> get details => requests
      .where((r) => r.startsWith('detail '))
      .map((r) => r.substring('detail '.length).split('|').first);

  @override
  Future<List<NetRecord>> fetchList(NetRecordPageSpec spec) async {
    requests.add('list ${spec.genre} ${spec.diffParam}');
    clock?.time = clock!.time.add(requestTime);
    return list(spec);
  }

  @override
  Future<NetMusicDetail> fetchDetail(String idx) async {
    final song = idx.substring('idx:'.length);
    requests.add('detail $song');
    clock?.time = clock!.time.add(requestTime);
    final page = await detail?.call(song);
    if (page != null) return page;
    final [title, category, type] = song.split('|');
    return musicDetail(
      title,
      type: type,
      category: category,
      playCount: playCount,
      lastPlayedAt: lastPlayedAt,
    );
  }

  @override
  void close() => closed++;
}

/// 清單上一列，有 `idx`。沒給 [achievement] 是沒玩過。
NetRecord listRow(
  String title, {
  int? achievement = 1000000,
  String type = 'dx',
  String category = 'maimai',
  String difficulty = 'master',
}) => NetRecord(
  title: title,
  difficulty: difficulty,
  type: type,
  level: '13',
  category: category,
  achievement: achievement,
  idx: 'idx:$title|$category|$type',
);

NetMusicDetail musicDetail(
  String title, {
  String type = 'dx',
  String category = 'maimai',
  int playCount = 5,
  DateTime? lastPlayedAt,
  List<String> difficulties = const ['master'],
}) => NetMusicDetail(
  title: title,
  type: type,
  category: category,
  charts: {
    for (final d in difficulties)
      d: NetChartPlayStats(
        playCount: playCount,
        lastPlayedAt: lastPlayedAt ?? DateTime.utc(2026, 12, 20, 12),
      ),
  },
);

const NetFetchException unreadablePage = NetFetchException(
  NetFetchErrorKind.parse,
  page: NetPageKind.musicDetail,
);
