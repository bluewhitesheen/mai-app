/// 兩區共用的遊玩紀錄設定。
class PlaySettings {
  const PlaySettings({this.startHour = 0});

  static const hours = [0, 1, 2, 3, 4, 5, 6];

  final int startHour;

  factory PlaySettings.fromStored(String? hour) => PlaySettings(
    startHour:
        hours.where((v) => '$v' == hour).firstOrNull ??
        const PlaySettings().startHour,
  );
}
