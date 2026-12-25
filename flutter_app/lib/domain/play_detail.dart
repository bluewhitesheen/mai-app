class NoteJudgements {
  const NoteJudgements({
    required this.criticalPerfect,
    required this.perfect,
    required this.great,
    required this.good,
    required this.miss,
  });

  final int criticalPerfect, perfect, great, good, miss;
  int get total => criticalPerfect + perfect + great + good + miss;

  Object get _values => (criticalPerfect, perfect, great, good, miss);

  @override
  bool operator ==(Object other) =>
      other is NoteJudgements && _values == other._values;

  @override
  int get hashCode => _values.hashCode;
}

class PlayDetail {
  const PlayDetail({
    this.tap,
    this.hold,
    this.slide,
    this.touch,
    this.breaks,
    this.fast,
    this.late,
    this.maxCombo,
    this.maxComboTotal,
    this.maxSync,
    this.maxSyncTotal,
  });

  final NoteJudgements? tap, hold, slide, touch, breaks;
  final int? fast, late, maxCombo, maxComboTotal, maxSync, maxSyncTotal;

  Object get _values => (
    tap,
    hold,
    slide,
    touch,
    breaks,
    fast,
    late,
    maxCombo,
    maxComboTotal,
    maxSync,
    maxSyncTotal,
  );

  @override
  bool operator ==(Object other) =>
      other is PlayDetail && _values == other._values;

  @override
  int get hashCode => _values.hashCode;
}
