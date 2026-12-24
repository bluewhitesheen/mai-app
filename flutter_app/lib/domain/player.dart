/// 首頁玩家卡用的玩家資料（同步時從 maimai DX NET 的會員首頁讀出來的）。
library;

class Player {
  const Player({
    required this.name,
    required this.title,
    required this.officialRating,
    required this.fetchedAt,
  });

  /// 玩家名稱
  final String name;

  /// 稱號，頁面上讀不到是 null
  final String? title;

  /// 官方頁面顯示的 Rating
  final int officialRating;

  /// 抓到的時間
  final DateTime fetchedAt;
}
