import 'dates.dart';
import 'play.dart';

class PlayCredit {
  const PlayCredit(this.plays);

  /// 依遊玩時間由舊到新。
  final List<Play> plays;

  DateTime get start => plays.first.playedAt;
  DateTime get end => plays.last.playedAt;
}

class PlayDay {
  const PlayDay(this.date, this.credits);

  final DateTime date;

  /// 新的在前。
  final List<PlayCredit> credits;

  Iterable<Play> get plays => credits.expand((credit) => credit.plays);

  /// 每首歌只取最早遊玩的一次，依時間由舊到新。
  Iterable<Play> get firstPlaysBySong sync* {
    final seen = <(String?, String?)>{};
    for (final credit in credits.reversed) {
      for (final play in credit.plays) {
        if (seen.add(_songKey(play))) yield play;
      }
    }
  }

  int get playCount => credits.fold(0, (n, credit) => n + credit.plays.length);
  int get songCount => _countSongs(plays);
  int get newBestCount => plays.where((play) => play.isNewBest).length;
}

(String?, String?) _songKey(Play play) =>
    (play.songId, play.songId == null ? play.title : null);

int _countSongs(Iterable<Play> plays) => plays.map(_songKey).toSet().length;

// 缺少 TRACK 時，用較長的空檔判斷是否已重新投幣。
const _creditGap = Duration(minutes: 20);

/// 先切道，再把整道歸到第一首的遊玩日。
List<PlayDay> groupPlayDays(List<Play> plays, {required int startHour}) {
  final ordered = plays.indexed.toList()
    ..sort((a, b) {
      final byTime = a.$2.playedAt.compareTo(b.$2.playedAt);
      if (byTime != 0) return byTime;
      final byTrack = a.$2.track.compareTo(b.$2.track);
      return byTrack != 0 ? byTrack : a.$1.compareTo(b.$1);
    });

  final credits = <List<Play>>[];
  var lastTrack = 0;
  for (final (_, play) in ordered) {
    if (credits.isEmpty ||
        play.playedAt.difference(credits.last.last.playedAt) > _creditGap ||
        (play.track != 0 && play.track <= lastTrack)) {
      credits.add([]);
      lastTrack = 0;
    }
    credits.last.add(play);
    if (play.track != 0) lastTrack = play.track;
  }

  final days = <DateTime, List<PlayCredit>>{};
  for (final plays in credits.reversed) {
    final credit = PlayCredit(List.unmodifiable(plays));
    final date = playDay(credit.start, startHour);
    (days[date] ??= []).add(credit);
  }
  return [
    for (final entry in days.entries)
      PlayDay(entry.key, List.unmodifiable(entry.value)),
  ];
}

class HistorySummary {
  const HistorySummary({
    required this.recentDays,
    required this.recentPlays,
    required this.recentSongs,
    required this.recentCredits,
  });

  final int recentDays;
  final int recentPlays;
  final int recentSongs;
  final int recentCredits;
}

HistorySummary summarizeHistory(
  List<PlayDay> playDays, {
  required DateTime now,
  required int startHour,
}) {
  final today = playDay(now, startHour);
  final recent = playDays.where((day) {
    final ago = calendarDaysBetween(day.date, today);
    return ago >= 0 && ago < 7;
  }).toList();
  return HistorySummary(
    recentDays: recent.length,
    recentSongs: _countSongs(recent.expand((day) => day.plays)),
    recentPlays: recent.fold(0, (n, day) => n + day.playCount),
    recentCredits: recent.fold(0, (n, day) => n + day.credits.length),
  );
}

const _weekdays = ['日', '一', '二', '三', '四', '五', '六'];

String playDayLabel(DateTime date) =>
    '${date.month}/${date.day}（${_weekdays[date.weekday % 7]}）';
