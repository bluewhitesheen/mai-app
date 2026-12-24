/// 遊玩次數（官方單曲頁，T24c）：各譜面的次數和最後遊玩時間，以及下次先抓哪些歌。
///
/// 官方一頁是一首歌的一種譜面（DX 或 STD），包含全部難度，所以挑選的單位是
/// [PlayStatsSong]，不是單一譜面。
library;

/// 一個譜面的遊玩次數。官方沒列出的難度（沒玩過）不會有這個物件。
class PlayStats {
  const PlayStats({
    required this.playCount,
    required this.lastPlayedAt,
    required this.fetchedAt,
  });

  final int playCount;

  /// 官方的最後遊玩時間（裝置時區），只到分。
  final DateTime lastPlayedAt;

  /// 什麼時候查的。
  final DateTime fetchedAt;
}

/// 讀不懂（或官方清單裡沒有）的歌，隔多久才再試。
const Duration playStatsSkipFor = Duration(days: 7);

/// 查詢比遊玩晚這麼久，官方的最後遊玩時間還是沒跟上，就不再當成「又玩過」。
const Duration _officialUpdateLag = Duration(days: 1);

/// 一首歌的一種譜面：有成績的才會有，挑選要抓哪些用（[planPlayStats]）。
class PlayStatsSong {
  const PlayStatsSong({
    required this.songId,
    required this.type,
    required this.achievement,
    this.constant = 0,
    this.inB50 = false,
    this.latestPlays = const {},
    this.officialLastPlayed = const {},
    this.fetchedAt,
    this.scoreChanged = false,
    this.skippedAt,
  });

  final String songId;

  /// `dx`／`std`
  final String type;

  /// 各難度裡最高的達成率（%）
  final double achievement;

  /// 有成績的難度裡最高的定數
  final double constant;

  /// 任一個難度在 B50 裡
  final bool inB50;

  /// 難度 → 存到的遊玩紀錄裡最近一次的時間
  final Map<String, DateTime> latestPlays;

  /// 難度 → 上次查到的官方最後遊玩時間
  final Map<String, DateTime> officialLastPlayed;

  /// 上次查成功的時間；null 是從沒查過
  final DateTime? fetchedAt;

  /// 上次查成功之後，同步到的成績變過
  final bool scoreChanged;

  /// 上次跳過（讀不懂、官方清單裡沒有）的時間；查成功就會清掉
  final DateTime? skippedAt;

  /// 上次查詢之後又玩過。從沒查過的不算（反正要抓）。
  bool get playedAgain {
    final fetchedAt = this.fetchedAt;
    if (fetchedAt == null) return false;
    return scoreChanged ||
        latestPlays.entries.any((e) {
          final official = officialLastPlayed[e.key];
          // 官方的時間只到分，遊玩紀錄有秒：取到分再比，同一分鐘的才不會每次都算又玩過。
          if (official != null && !_toMinute(e.value).isAfter(official)) {
            return false;
          }
          // 不能只跟查詢時間比：官方要整道結束才更新，玩完馬上查會拿到舊的。但隔很久查
          // 還是舊的，就是官方不會更新了，不然這首每次都會重抓。
          return fetchedAt.difference(e.value) < _officialUpdateLag;
        });
  }

  /// 最近一次遊玩：遊玩紀錄和官方時間裡最晚的。
  DateTime? get lastPlayed => [
    ...latestPlays.values,
    ...officialLastPlayed.values,
  ].fold(null, (a, b) => a == null || b.isAfter(a) ? b : a);
}

DateTime _toMinute(DateTime t) => DateTime.fromMillisecondsSinceEpoch(
  t.millisecondsSinceEpoch ~/ 60000 * 60000,
);

/// 要抓哪些、照什麼順序。
class PlayStatsPlan {
  const PlayStatsPlan({required this.targets, required this.skippedCount});

  /// 要抓的，照順序。
  final List<PlayStatsSong> targets;

  /// 最近 [playStatsSkipFor] 內跳過，這次先不抓的首數。
  final int skippedCount;
}

/// 從有成績的 [songs] 挑出要抓的，順序固定（跟傳入的順序無關）：
///
/// 1. 上次查詢後又玩過的（[PlayStatsSong.playedAgain]）
/// 2. 從沒查過的
/// 3. 之前跳過、已經隔了 [playStatsSkipFor] 的。放最後，才不會擋住別首
///
/// 每一組裡 B50 優先，再照最近遊玩、達成率、定數（都是大的在前）。
PlayStatsPlan planPlayStats(
  Iterable<PlayStatsSong> songs, {
  required DateTime now,
}) {
  final groups = <(int, PlayStatsSong)>[];
  var skipped = 0;
  for (final s in songs) {
    final wanted = s.playedAgain || s.fetchedAt == null;
    if (!wanted) continue;
    if (s.skippedAt case final at?) {
      if (now.difference(at) < playStatsSkipFor) {
        skipped++;
      } else {
        groups.add((2, s));
      }
    } else {
      groups.add((s.playedAgain ? 0 : 1, s));
    }
  }
  groups.sort((x, y) {
    final (groupA, a) = x;
    final (groupB, b) = y;
    int millis(PlayStatsSong s) => s.lastPlayed?.millisecondsSinceEpoch ?? 0;
    for (final c in [
      groupA.compareTo(groupB),
      (b.inB50 ? 1 : 0).compareTo(a.inB50 ? 1 : 0),
      millis(b).compareTo(millis(a)),
      b.achievement.compareTo(a.achievement),
      b.constant.compareTo(a.constant),
      a.songId.compareTo(b.songId),
      a.type.compareTo(b.type),
    ]) {
      if (c != 0) return c;
    }
    return 0;
  });
  return PlayStatsPlan(
    targets: List.unmodifiable([for (final (_, s) in groups) s]),
    skippedCount: skipped,
  );
}
