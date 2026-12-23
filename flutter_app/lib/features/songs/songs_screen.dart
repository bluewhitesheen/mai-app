import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/mock.dart' as mock;
import '../../domain/rating.dart';
import '../../domain/song_list.dart';
import '../../widgets/widgets.dart';
import 'rank_distribution_card.dart';

/// 歌曲分頁（原型 `app/src/app/(tabs)/songs.tsx`）：搜尋、等級篩選、
/// 評價分布、隱藏未遊玩、譜面清單。
///
/// 篩選狀態放在 widget 的 State；StatefulShellRoute.indexedStack 會保留這個
/// State，所以切分頁再切回來，篩選和捲動位置都還在。目前用 `mock.dart` 的假資料，
/// T17 換成資料庫（屆時篩選狀態可以改放 provider）。
class SongsScreen extends StatefulWidget {
  const SongsScreen({super.key, this.charts, this.records});

  /// 全部譜面；null 用假資料。測試用。
  final List<Chart>? charts;

  /// 譜面 id → 最佳成績；null 用假資料。測試用。
  final Map<String, BestRecord>? records;

  @override
  State<SongsScreen> createState() => _SongsScreenState();
}

/// 等級篩選的選項，null 是全部。值是 [levelLabel] 的結果。
const List<String?> _levels = [null, '12+', '13', '13+'];

/// 目前只看 MASTER（原型和假資料都只有 MASTER）。之後要加難度篩選就改這裡。
const Difficulty _difficulty = Difficulty.master;

class _SongsScreenState extends State<SongsScreen> {
  final _query = TextEditingController();
  String? _level = '13+';
  bool _hideUnplayed = false;
  String _lastQuery = '';
  late SongList _list;

  List<Chart> get _charts => widget.charts ?? mock.charts;
  Map<String, BestRecord> get _records =>
      widget.records ?? mock.recordByChartId;

  @override
  void initState() {
    super.initState();
    _list = _compute();
    _query.addListener(_onQueryChanged);
  }

  @override
  void didUpdateWidget(SongsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.charts != widget.charts ||
        oldWidget.records != widget.records) {
      _list = _compute();
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  SongList _compute() => buildSongList(
    _charts,
    _records,
    query: _query.text,
    level: _level,
    difficulty: _difficulty,
    hideUnplayed: _hideUnplayed,
  );

  /// 改條件並重算清單（只在條件變的時候算，不在每次 build 算）。
  void _update(VoidCallback change) => setState(() {
    change();
    _list = _compute();
  });

  void _onQueryChanged() {
    // 游標移動、選字也會觸發 listener，只有文字變了才重算。
    if (_query.text == _lastQuery) return;
    _lastQuery = _query.text;
    _update(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final charts = _list.charts;
    final levelName = _level == null ? '全部' : 'Lv.$_level';

    return AppScreen(
      title: '歌曲',
      itemCount: charts.length,
      itemBuilder: (context, i) {
        final chart = charts[i];
        final record = _records[chart.id];
        return ChartRow(
          key: ValueKey(chart.id),
          chart: chart,
          detail: recordDetail(record),
          value: chart.constant.toStringAsFixed(1),
          sub: recordGrade(record),
        );
      },
      children: [
        _SearchField(controller: _query),
        Segmented<String?>(
          value: _level,
          onChanged: (v) => _update(() => _level = v),
          options: [
            for (final l in _levels)
              SegmentOption(l, l == null ? '全部' : 'Lv.$l'),
          ],
        ),
        RankDistributionCard(
          title: '$levelName · ${_difficulty.label}',
          distribution: _list.distribution,
        ),
        _ListHeader(
          count: charts.length,
          hideUnplayed: _hideUnplayed,
          onHideUnplayedChanged: (v) => _update(() => _hideUnplayed = v),
        ),
        if (charts.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Text(
              '沒有符合的譜面',
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: colors.textMuted),
            ),
          ),
      ],
    );
  }
}

/// 膠囊形搜尋框，有字時右邊出現清除鈕。
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.lg, right: 4),
          child: Row(
            spacing: 10,
            children: [
              Icon(Icons.search, size: 18, color: colors.textMuted),
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  // 手機上點輸入框外面預設不會收鍵盤；這裡收掉（包括點底部分頁）。
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  style: AppText.body.copyWith(color: colors.text),
                  cursorColor: colors.accent,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: '搜尋歌名',
                    hintStyle: AppText.body.copyWith(color: colors.textMuted),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => controller.text.isEmpty
                    ? const SizedBox(width: 8)
                    : IconButton(
                        onPressed: controller.clear,
                        tooltip: '清除搜尋',
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: colors.textSecondary,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 清單上方：`譜面 N 個` 和「隱藏未遊玩」開關。
class _ListHeader extends StatelessWidget {
  const _ListHeader({
    required this.count,
    required this.hideUnplayed,
    required this.onHideUnplayedChanged,
  });

  final int count;
  final bool hideUnplayed;
  final ValueChanged<bool> onHideUnplayedChanged;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    // 兩邊都是 Flexible：各自最多拿一半，放得下時用 spaceBetween 貼齊兩側。
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      spacing: AppSpacing.sm,
      children: [
        Flexible(
          child: Text(
            '譜面 $count 個',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body
                .merge(AppText.number)
                .copyWith(fontWeight: FontWeight.w600, color: colors.text),
          ),
        ),
        // 文字和開關合成一個語意節點，點文字也能切換。
        Flexible(
          child: MergeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onHideUnplayedChanged(!hideUnplayed),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.sm,
                children: [
                  Flexible(
                    child: Text(
                      '隱藏未遊玩',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.small.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  Switch(
                    value: hideUnplayed,
                    onChanged: onHideUnplayedChanged,
                    activeTrackColor: colors.accent,
                    activeThumbColor: colors.text,
                    inactiveTrackColor: colors.border,
                    inactiveThumbColor: colors.text,
                    trackOutlineColor: const WidgetStatePropertyAll(
                      Colors.transparent,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
