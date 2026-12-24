import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../domain/rating.dart';
import '../../domain/rating_trend.dart';
import '../../domain/rating_view.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';
import 'rating_total_card.dart';
import 'suggestion_card.dart';

/// Rating 分頁（原型 `app/src/app/(tabs)/rating.tsx`）：總分卡（含走勢）、
/// 舊曲／新曲／全部切換、B50 清單、推薦提升。
///
/// 計算都在 `domain/rating.dart`、`domain/rating_view.dart`、
/// `domain/rating_trend.dart`，這裡只排版。
/// 切換狀態放在 State；StatefulShellRoute.indexedStack 會保留這個 State，
/// 所以切分頁再切回來，切換和捲動位置都還在。
///
/// 資料從 [userDataProvider] 讀；沒同步過成績時只顯示 [SyncPrompt]。
class RatingScreen extends ConsumerStatefulWidget {
  const RatingScreen({super.key, this.records, this.snapshots, this.now});

  /// 全部最佳成績；null 讀 [userDataProvider]。測試用。
  final List<BestRecord>? records;

  /// 全部 rating snapshot（順序不拘）；null 讀 [userDataProvider]。測試用。
  final List<RatingSnapshot>? snapshots;

  /// 走勢期間的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  ConsumerState<RatingScreen> createState() => _RatingScreenState();
}

class _RatingScreenState extends ConsumerState<RatingScreen> {
  TrendPeriod _period = TrendPeriod.quarter;
  B50Section _section = B50Section.old;

  /// 上次計算用的輸入（換了才重算，不在每次 build 算）
  List<BestRecord>? _records;
  List<RatingSnapshot>? _snapshots;
  DateTime? _now;

  late B50 _b50;
  late List<RatingSuggestion> _suggestions;
  late B50SectionView _view;
  late RatingTrend? _trend;
  late RatingChange? _recentChange;
  late int _snapshotCount;

  void _computeIfChanged(
    List<BestRecord> records,
    List<RatingSnapshot> snapshots,
  ) {
    if (identical(records, _records) &&
        identical(snapshots, _snapshots) &&
        widget.now == _now) {
      return;
    }
    _records = records;
    _snapshots = snapshots;
    _now = widget.now;
    _b50 = computeB50(records);
    _suggestions = suggestImprovements(_b50);
    _view = b50Section(_b50, _section);
    _updateTrend();
    _recentChange = latestRatingChange(snapshots);
    _snapshotCount = snapshots.length;
  }

  void _updateTrend() {
    _trend = buildRatingTrend(
      _snapshots!,
      now: widget.now ?? DateTime.now(),
      days: _period.days,
    );
  }

  void _select(B50Section section) => setState(() {
    _section = section;
    _view = b50Section(_b50, section);
  });

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final needData = widget.records == null || widget.snapshots == null;
    final data = needData ? ref.watch(userDataProvider) : null;
    final records = widget.records ?? data?.value?.bestRecords;
    final snapshots = widget.snapshots ?? data?.value?.ratingSnapshots;
    if (records == null || snapshots == null) {
      return AppScreen(
        title: 'Rating',
        children: [
          LoadingHint(
            loading: !(data?.hasError ?? false),
            text: (data?.hasError ?? false) ? '讀取成績失敗，請重新開啟 app 再試一次' : '載入成績…',
          ),
        ],
      );
    }
    if (widget.records == null) {
      final d = data!.value!;
      if (!d.hasRecords) {
        return AppScreen(
          title: 'Rating',
          tag: Pill(label: d.region.label),
          children: [
            SyncPrompt(
              regionLabel: d.region.label,
              message: '登入 maimai DX NET 抓取成績後，這裡會顯示 B50 和推薦提升的譜面。',
              onSync: () => context.push(AppRoutes.sync),
            ),
          ],
        );
      }
    }
    _computeIfChanged(records, snapshots);
    final rows = _view.rows;
    final region = data?.value?.region;
    return AppScreen(
      title: 'Rating',
      tag: region == null ? null : Pill(label: region.label),
      // 圖片用 userDataProvider 的成績，沒有能算 rating 的就不顯示
      trailing: region == null || records.isEmpty
          ? null
          : IconButton(
              onPressed: () => context.push(AppRoutes.b50Image),
              tooltip: '產生 B50 圖片',
              icon: const Icon(Icons.image_outlined),
            ),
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
          onTap: openSongCallback(context, region: region, chart: r.chart),
        );
      },
      footer: [SuggestionCard(suggestions: _suggestions, region: region)],
      children: [
        RatingTotalCard(
          b50: _b50,
          trend: _trend,
          period: _period,
          onPeriodChanged: (period) => setState(() {
            _period = period;
            _updateTrend();
          }),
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
