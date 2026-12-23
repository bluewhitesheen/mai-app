import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/mock.dart' as mock;
import '../../domain/rating.dart';
import '../../domain/rating_trend.dart';
import '../../domain/rating_view.dart';
import '../../widgets/widgets.dart';
import 'rating_total_card.dart';
import 'suggestion_card.dart';

/// Rating 分頁（原型 `app/src/app/(tabs)/rating.tsx`）：總分卡（含走勢）、
/// 舊曲／新曲／全部切換、B50 清單、推薦提升。
///
/// 計算都在 `domain/rating.dart`、`domain/rating_view.dart`、
/// `domain/rating_trend.dart`，這裡只排版。
/// 切換狀態放在 State；StatefulShellRoute.indexedStack 會保留這個 State，
/// 所以切分頁再切回來，切換和捲動位置都還在。T17 改成從資料庫讀。
class RatingScreen extends StatefulWidget {
  const RatingScreen({super.key, this.records, this.snapshots, this.now});

  /// 全部最佳成績；null 用假資料。測試用。
  final List<BestRecord>? records;

  /// 全部 rating snapshot（順序不拘）；null 用假資料。測試用。
  final List<RatingSnapshot>? snapshots;

  /// 走勢期間的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  State<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends State<RatingScreen> {
  B50Section _section = B50Section.old;
  late B50 _b50;
  late List<RatingSuggestion> _suggestions;
  late B50SectionView _view;
  late RatingTrend? _trend;
  late RatingChange? _recentChange;
  late int _snapshotCount;

  @override
  void initState() {
    super.initState();
    _compute();
  }

  @override
  void didUpdateWidget(RatingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.records != widget.records ||
        oldWidget.snapshots != widget.snapshots ||
        oldWidget.now != widget.now) {
      _compute();
    }
  }

  void _compute() {
    _b50 = computeB50(widget.records ?? mock.bestRecords);
    _suggestions = suggestImprovements(_b50);
    _view = b50Section(_b50, _section);
    final snapshots = widget.snapshots ?? mock.ratingSnapshots;
    _trend = buildRatingTrend(snapshots, now: widget.now ?? DateTime.now());
    _recentChange = latestRatingChange(snapshots);
    _snapshotCount = snapshots.length;
  }

  void _select(B50Section section) => setState(() {
    _section = section;
    _view = b50Section(_b50, section);
  });

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final rows = _view.rows;
    return AppScreen(
      title: 'Rating',
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final r = rows[i];
        return ChartRow(
          key: ValueKey(r.chart.id),
          chart: r.chart,
          index: i + 1,
          detail: '${r.achievement.toStringAsFixed(4)}%',
          value: '${r.rating}',
          sub: r.combo == ComboMark.none ? r.rank : r.combo.label,
        );
      },
      footer: [SuggestionCard(suggestions: _suggestions)],
      children: [
        RatingTotalCard(
          b50: _b50,
          trend: _trend,
          recentChange: _recentChange,
          snapshotCount: _snapshotCount,
        ),
        Segmented<B50Section>(
          value: _section,
          onChanged: _select,
          options: [
            SegmentOption(B50Section.old, '舊曲 ${_b50.old.length}'),
            SegmentOption(B50Section.fresh, '新曲 ${_b50.fresh.length}'),
            SegmentOption(
              B50Section.all,
              '全部 ${_b50.old.length + _b50.fresh.length}',
            ),
          ],
        ),
        _SubtotalRow(view: _view),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Text(
              '還沒有成績',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: colors.textMuted),
            ),
          ),
      ],
    );
  }
}

/// 清單上方：`合計 10716`、`底分 298`。
class _SubtotalRow extends StatelessWidget {
  const _SubtotalRow({required this.view});

  final B50SectionView view;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final muted = AppText.small
        .merge(AppText.number)
        .copyWith(color: colors.textMuted);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      spacing: AppSpacing.sm,
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              text: '合計 ',
              children: [
                TextSpan(
                  text: '${view.total}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colors.text,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
        Flexible(
          child: Text(
            '底分 ${view.floor ?? '-'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
      ],
    );
  }
}
