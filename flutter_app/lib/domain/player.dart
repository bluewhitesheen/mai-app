/// 首頁玩家卡用的玩家資料。同步做好之後從 maimai DX NET 的玩家資料頁解析。
library;

class Player {
  const Player({
    required this.name,
    required this.title,
    required this.dan,
    required this.lastSync,
  });

  /// 玩家名稱
  final String name;

  /// 稱號
  final String title;

  /// 段位，例如「真初段」
  final String dan;

  /// 上次同步的時間
  final DateTime lastSync;
}
