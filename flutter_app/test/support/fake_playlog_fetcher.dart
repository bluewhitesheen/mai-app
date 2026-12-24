import 'package:mai_app/data/net/net_playlog_fetcher.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_session.dart';

/// 假的「抓最近遊玩紀錄」：預設回空的，不碰網路、不等。
class FakePlaylogFetcher implements NetPlaylogFetcher {
  FakePlaylogFetcher([this.respond]);

  Future<List<NetPlay>?> Function()? respond;
  int calls = 0;
  bool Function()? isCancelled;

  @override
  Future<List<NetPlay>?> fetchPlaylog(
    NetSession session, {
    bool Function()? isCancelled,
  }) async {
    calls++;
    this.isCancelled = isCancelled;
    return respond == null ? const [] : await respond!();
  }
}

/// 一筆假的遊玩紀錄（MASTER）。
NetPlay netPlay(
  String title, {
  required DateTime playedAt,
  int track = 1,
  int achievement = 1000000,
  String type = 'dx',
  String difficulty = 'master',
  bool isNewBest = false,
  String? imageName,
}) => NetPlay(
  playedAt: playedAt,
  track: track,
  title: title,
  type: type,
  difficulty: difficulty,
  level: '13',
  achievement: achievement,
  isNewBest: isNewBest,
  imageName: imageName,
);
