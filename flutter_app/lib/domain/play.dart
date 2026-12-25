import 'rating.dart';

class Play {
  /// [chart] 和 [title] 至少要給一個；沒給 [title] 就用譜面的曲名。
  Play({
    required this.playedAt,
    required this.chart,
    required this.achievement,
    this.track = 0,
    this.isNewBest = false,
    String? title,
    String? songId,
    String? imageName,
  }) : title = title ?? chart!.title,
       songId = songId ?? chart?.songId,
       imageName = imageName ?? chart?.imageName;

  final DateTime playedAt;

  /// 0 表示不知道 TRACK 編號。
  final int track;

  /// null 是無法辨識的譜面；照樣算進遊玩次數和每日首數。
  final Chart? chart;
  final String title;
  final String? songId;
  final String? imageName;
  final double achievement;

  /// 這次讓該譜面最佳成績更新了
  final bool isNewBest;
}
