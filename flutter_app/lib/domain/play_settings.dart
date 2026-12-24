import 'sessions.dart';

/// 兩區共用的遊玩紀錄設定。
class PlaySettings {
  const PlaySettings({
    this.startHour = 0,
    this.gapMinutes = defaultSessionGapMin,
  });

  static const hours = [0, 1, 2, 3, 4, 5, 6];
  static const gaps = [15, 30, 45, 60, 90, 120];

  final int startHour;
  final int gapMinutes;

  factory PlaySettings.fromStored(String? hour, String? gap) {
    const defaults = PlaySettings();
    return PlaySettings(
      startHour:
          hours.where((v) => '$v' == hour).firstOrNull ?? defaults.startHour,
      gapMinutes:
          gaps.where((v) => '$v' == gap).firstOrNull ?? defaults.gapMinutes,
    );
  }
}
