import 'package:mai_app/domain/play_detail.dart';

const examplePlayDetail = PlayDetail(
  tap: NoteJudgements(
    criticalPerfect: 156,
    perfect: 127,
    great: 24,
    good: 2,
    miss: 3,
  ),
  hold: NoteJudgements(
    criticalPerfect: 28,
    perfect: 16,
    great: 1,
    good: 0,
    miss: 0,
  ),
  slide: NoteJudgements(
    criticalPerfect: 157,
    perfect: 0,
    great: 4,
    good: 11,
    miss: 1,
  ),
  breaks: NoteJudgements(
    criticalPerfect: 1,
    perfect: 1,
    great: 0,
    good: 0,
    miss: 0,
  ),
  maxCombo: 371,
  maxComboTotal: 532,
  maxSync: 544,
  maxSyncTotal: 1064,
  fast: 12,
  late: 7,
);
