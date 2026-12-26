import '../../domain/rating.dart';

const scoreImageDifficulties = [
  Difficulty.basic,
  Difficulty.advanced,
  Difficulty.expert,
  Difficulty.master,
  Difficulty.reMaster,
];

typedef ScoreImageRange = ({int from, int to});

int? parseScoreConstant(String input) {
  final value = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d)?$').hasMatch(value)) return null;
  final scaled = (double.tryParse(value) ?? double.infinity) * 10;
  return scaled.isFinite && scaled < 9223372036854775808.0
      ? scaled.round()
      : null;
}

String? scoreRangeError(String from, String to) {
  final start = parseScoreConstant(from);
  final end = parseScoreConstant(to);
  if (from.trim().isEmpty) return '請輸入「從」的定數。';
  if (start == null) return '「從」請輸入數字，最多一位小數。';
  if (to.trim().isEmpty) return '請輸入「到」的定數。';
  if (end == null) return '「到」請輸入數字，最多一位小數。';
  if (start > end) return '「從」的定數不能大於「到」。';
  return null;
}

String scoreConstantLabel(int tenths) => '${tenths ~/ 10}.${tenths % 10}';

String scoreAchievementLabel(double achievement) {
  // 用原始達成率檢查百分位邊界，避免 99.05 乘 100 後落在 9905 的前一位。
  final nearest = (achievement * 100).round();
  final cents = nearest / 100 > achievement ? nearest - 1 : nearest;
  return '${(cents / 100).toStringAsFixed(2)}%';
}

typedef ScoreImageEntry = ({Chart chart, BestRecord? record});

typedef ScoreImageSection = ({
  int constant,
  int total,
  int played,
  int sss,
  List<ScoreImageEntry> entries,
});

typedef ScoreImageSelection = ({
  int total,
  int played,
  List<ScoreImageSection> sections,
});

ScoreImageSelection selectScoreImageCharts(
  List<Chart> charts,
  Map<String, BestRecord> records, {
  required ScoreImageRange range,
  required Set<Difficulty> difficulties,
  required bool hideUnplayed,
}) {
  final groups = <int, List<ScoreImageEntry>>{};
  for (final chart in charts) {
    final constant = chart.constant;
    if (constant == null ||
        chart.isUtage ||
        chart.difficulty == Difficulty.utage ||
        (difficulties.isNotEmpty && !difficulties.contains(chart.difficulty))) {
      continue;
    }
    final tenths = (constant * 10).round();
    if (tenths < range.from || tenths > range.to) continue;
    (groups[tenths] ??= []).add((chart: chart, record: records[chart.id]));
  }
  var total = 0;
  var played = 0;
  final sections = <ScoreImageSection>[];
  final constants = groups.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final constant in constants) {
    final entries = groups[constant]!;
    final playedEntries =
        [
          for (final (index, entry) in entries.indexed)
            if (entry.record != null) (index, entry),
        ]..sort((a, b) {
          final byAchievement = b.$2.record!.achievement.compareTo(
            a.$2.record!.achievement,
          );
          return byAchievement != 0 ? byAchievement : a.$1.compareTo(b.$1);
        });
    total += entries.length;
    played += playedEntries.length;
    if (hideUnplayed && playedEntries.isEmpty) continue;
    sections.add((
      constant: constant,
      total: entries.length,
      played: playedEntries.length,
      sss: playedEntries
          .where((item) => item.$2.record!.achievement >= 100)
          .length,
      entries: [
        for (final (_, entry) in playedEntries) entry,
        if (!hideUnplayed) ...entries.where((entry) => entry.record == null),
      ],
    ));
  }
  return (total: total, played: played, sections: sections);
}
