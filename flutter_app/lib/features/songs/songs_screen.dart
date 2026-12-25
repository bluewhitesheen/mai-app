import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/songs/catalog_import.dart';
import '../../domain/rating.dart';
import '../../domain/song_list.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import '../song_detail/open_song.dart';
import 'rank_distribution_card.dart';

/// 歌曲分頁（原型 `app/src/app/(tabs)/songs.tsx`）：搜尋、難度和等級篩選、
/// 評價分布、隱藏未遊玩、譜面清單。
///
/// 難度、等級、版本和排序都用 [OptionPicker]（點了從下方拉出選單）。等級選項是目前
/// 地區、目前難度的資料裡實際有的等級（[availableLevels]）加上「全部」；
/// 難度、等級、版本預設都是全部。四個按鈕擠在同一列，所以按鈕上用縮寫。
/// 選的等級在目前的資料裡不存在（換了難度或地區）就當作全部。
///
/// 篩選狀態放在 widget 的 State；StatefulShellRoute.indexedStack 會保留這個
/// State，所以切分頁再切回來，篩選和捲動位置都還在。
///
/// 譜面從資料庫讀（[regionChartsProvider]，正在看的那一區的目錄），成績從
/// [userDataProvider]（沒同步過就全部是「未遊玩」，清單上方多一張
/// [SyncPrompt]）。啟動匯入還沒做完時顯示載入中。
class SongsScreen extends ConsumerStatefulWidget {
  const SongsScreen({super.key, this.charts, this.records});

  /// 全部譜面；null 讀 [regionChartsProvider]。測試用。
  final List<Chart>? charts;

  /// 譜面 id → 最佳成績；null 讀 [userDataProvider]。測試用。
  final Map<String, BestRecord>? records;

  @override
  ConsumerState<SongsScreen> createState() => _SongsScreenState();
}

/// 難度選擇按鈕（測試用）。
const songsDifficultyPickerKey = ValueKey('songs.difficultyPicker');

/// 等級選擇按鈕（測試用）。
const songsLevelPickerKey = ValueKey('songs.levelPicker');

const songsVersionPickerKey = ValueKey('songs.versionPicker');
const songsSortPickerKey = ValueKey('songs.sortPicker');

class _SongsScreenState extends ConsumerState<SongsScreen> {
  final _query = TextEditingController();

  /// null 是全部。
  Difficulty? _difficulty;

  /// 使用者選的等級，null 是全部。畫面上用的是 [levelOrAll] 之後的值。
  String? _level;
  int? _versionId;
  SongSort _sort = SongSort.constantDesc;

  /// null 是使用者還沒動過開關：有成績就隱藏，完全沒有成績時不隱藏（不然清單
  /// 是空的）。
  bool? _hideUnplayed;
  String _lastQuery = '';

  /// 上次算清單用的條件以外的輸入（資料換了才重算）
  List<Chart>? _listCharts;
  Map<String, BestRecord>? _listRecords;
  SongList? _list;

  /// 上次算等級選項用的資料和難度
  List<Chart>? _levelsCharts;
  Difficulty? _levelsDifficulty;
  List<String> _levels = const [];

  List<Chart>? _versionsCharts;
  List<ChartVersion> _versions = const [];

  List<ChartVersion> _versionsFor(List<Chart> charts) {
    if (!identical(charts, _versionsCharts)) {
      _versionsCharts = charts;
      _versions = availableVersions(charts);
    }
    return _versions;
  }

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// 目前難度的等級選項；資料或難度變了才重算。
  List<String> _levelsFor(List<Chart> charts) {
    if (!identical(charts, _levelsCharts) || _difficulty != _levelsDifficulty) {
      _levelsCharts = charts;
      _levelsDifficulty = _difficulty;
      _levels = availableLevels(charts, difficulty: _difficulty);
    }
    return _levels;
  }

  /// 只在條件或資料變的時候重算。等級和版本用畫面上實際顯示的值。
  SongList _listFor(
    List<Chart> charts,
    Map<String, BestRecord> records,
    String? level,
    int? versionId,
  ) {
    if (_list case final list?
        when identical(charts, _listCharts) &&
            identical(records, _listRecords)) {
      return list;
    }
    _listCharts = charts;
    _listRecords = records;
    return _list = buildSongList(
      charts,
      records,
      query: _query.text,
      level: level,
      versionId: versionId,
      sort: _sort,
      difficulty: _difficulty,
      hideUnplayed: _hidesUnplayed(records),
    );
  }

  bool _hidesUnplayed(Map<String, BestRecord> records) =>
      _hideUnplayed ?? records.isNotEmpty;

  /// 換難度：選的等級在新難度沒有就回到全部。
  /// 畫面上看到的等級是全部（選的等級在舊難度就不存在）時，換完也是全部。
  void _onDifficultyChanged(Difficulty? d, List<Chart> charts) {
    final shown = levelOrAll(_level, _levelsFor(charts));
    _update(() {
      _difficulty = d;
      _level = levelForDifficulty(charts, shown, d);
    });
  }

  /// 改條件，下次 build 重算清單。
  void _update(VoidCallback change) => setState(() {
    change();
    _list = null;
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
    // 正在看的區域；譜面和成績都讀這一區。測試直接給資料時不看。
    final region = widget.charts != null && widget.records != null
        ? null
        : ref.watch(viewedRegionProvider);
    final tag = region == null ? null : Pill(label: region.label);
    final allCharts = widget.charts != null
        ? AsyncData(widget.charts!)
        : region == null
        ? const AsyncLoading<List<Chart>>()
        : ref.watch(regionChartsProvider(region));
    final records = widget.records != null
        ? AsyncData(widget.records!)
        : ref.watch(userDataProvider).whenData((d) => d.recordByChartId);
    final (chartsValue, recordsValue) = (allCharts.value, records.value);
    // 資料還沒好（載入中、讀不到、沒有譜面）時篩選按鈕顯示預設值、不能按。
    final ready =
        chartsValue != null && recordsValue != null && chartsValue.isNotEmpty;
    final levels = ready ? _levelsFor(chartsValue) : null;
    final level = levels == null ? _level : levelOrAll(_level, levels);
    final versions = ready ? _versionsFor(chartsValue) : const <ChartVersion>[];
    final versionId = versionOrAll(_versionId, versions);
    final filters = [
      _SearchField(controller: _query),
      _FilterPickers(
        difficulty: _difficulty,
        level: level,
        levels: levels ?? const [],
        versionId: versionId,
        versions: versions,
        sort: _sort,
        onDifficultyChanged: ready
            ? (d) => _onDifficultyChanged(d, chartsValue)
            : null,
        onLevelChanged: ready ? (v) => _update(() => _level = v) : null,
        onVersionChanged: ready ? (v) => _update(() => _versionId = v) : null,
        onSortChanged: ready ? (s) => _update(() => _sort = s) : null,
      ),
    ];

    // 載入中、讀不到歌曲資料：只留搜尋和篩選，下面放說明。
    if (chartsValue == null || recordsValue == null) {
      final failed = allCharts.hasError || records.hasError;
      return AppScreen(
        title: '歌曲',
        tag: tag,
        children: [
          ...filters,
          LoadingHint(
            loading: !failed,
            text: failed ? '讀取歌曲資料失敗，請重新開啟 app 再試一次' : '載入歌曲資料…',
          ),
        ],
      );
    }
    if (chartsValue.isEmpty && widget.charts == null) {
      final import = ref.watch(catalogImportProvider).value;
      return AppScreen(
        title: '歌曲',
        tag: tag,
        children: [
          ...filters,
          LoadingHint(
            loading: false,
            text: import?.status == CatalogImportStatus.failed
                ? '歌曲資料匯入失敗，請重新開啟 app 再試一次'
                : '沒有歌曲資料',
          ),
        ],
      );
    }

    // 沒同步過成績的那一區；測試直接給成績時不看。
    final userData = widget.records == null
        ? ref.watch(userDataProvider).value
        : null;
    final list = _listFor(chartsValue, recordsValue, level, versionId);
    final charts = list.charts;
    return AppScreen(
      title: '歌曲',
      tag: tag,
      itemCount: charts.length,
      itemBuilder: (context, i) {
        final chart = charts[i];
        final record = recordsValue[chart.id];
        return ChartRow(
          key: ValueKey(chart.id),
          chart: chart,
          detail: recordDetail(record),
          value: chart.constantLabel,
          sub: recordGrade(record),
          onTap: openSongCallback(context, region: region, chart: chart),
        );
      },
      children: [
        ...filters,
        if (userData != null && !userData.hasRecords)
          SyncPrompt(
            regionLabel: userData.region.label,
            message: '登入 maimai DX NET 抓取成績後，這裡會顯示每個譜面的達成率。',
            onSync: () => context.push(AppRoutes.sync),
          ),
        RankDistributionCard(
          title: level == null && _difficulty == null
              ? '全部'
              : [?level, ?_difficulty?.label].join(' · '),
          distribution: list.distribution,
        ),
        _ListHeader(
          count: charts.length,
          hideUnplayed: _hidesUnplayed(recordsValue),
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

/// 按鈕上的難度縮寫。
String _shortDifficulty(Difficulty d) => switch (d) {
  Difficulty.basic => 'BSC',
  Difficulty.advanced => 'ADV',
  Difficulty.expert => 'EXP',
  Difficulty.master => 'MAS',
  Difficulty.reMaster => 'Re:M',
  Difficulty.utage => '宴',
};

/// 難度、等級、版本、排序四個選擇按鈕，擠在同一列。寬度依按鈕上最長的字分配，
/// 還是放不下時由 [OptionPicker] 縮小字。
class _FilterPickers extends StatelessWidget {
  const _FilterPickers({
    required this.difficulty,
    required this.level,
    required this.levels,
    required this.versionId,
    required this.versions,
    required this.sort,
    required this.onDifficultyChanged,
    required this.onLevelChanged,
    required this.onVersionChanged,
    required this.onSortChanged,
  });

  /// null 是全部。
  final Difficulty? difficulty;
  final String? level;

  /// 等級選項（不含全部），由低到高。
  final List<String> levels;
  final int? versionId;
  final List<ChartVersion> versions;
  final SongSort sort;

  final ValueChanged<Difficulty?>? onDifficultyChanged;
  final ValueChanged<String?>? onLevelChanged;
  final ValueChanged<int?>? onVersionChanged;
  final ValueChanged<SongSort>? onSortChanged;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Row(
      spacing: AppSpacing.xs,
      children: [
        Expanded(
          flex: 72,
          child: OptionPicker<Difficulty?>(
            key: songsDifficultyPickerKey,
            title: '難度',
            value: difficulty,
            compact: true,
            // 難度一列一個，像清單。
            minOptionWidth: double.infinity,
            options: [
              const PickerOption(null, '全部', buttonLabel: 'ALL'),
              for (final d in Difficulty.values)
                PickerOption(
                  d,
                  d.label,
                  buttonLabel: _shortDifficulty(d),
                  color: colors.difficulty(d),
                ),
            ],
            onChanged: onDifficultyChanged,
          ),
        ),
        Expanded(
          flex: 54,
          child: OptionPicker<String?>(
            key: songsLevelPickerKey,
            title: '等級',
            value: level,
            compact: true,
            options: [
              const PickerOption(null, '全部'),
              for (final l in levels) PickerOption(l, l),
            ],
            onChanged: onLevelChanged,
          ),
        ),
        Expanded(
          flex: 98,
          child: OptionPicker<int?>(
            key: songsVersionPickerKey,
            title: '版本',
            value: versionId,
            compact: true,
            options: const [PickerOption(null, '全部', buttonLabel: '全部版本')],
            pairedRows: [
              for (final row in versionRows(versions))
                [for (final v in row) PickerOption(v.id, versionLabel(v.name))],
            ],
            onChanged: onVersionChanged,
          ),
        ),
        Expanded(
          flex: 84,
          child: OptionPicker<SongSort>(
            key: songsSortPickerKey,
            title: '排序',
            value: sort,
            compact: true,
            minOptionWidth: double.infinity,
            options: [
              for (final s in SongSort.values)
                PickerOption(s, s.label, buttonLabel: s.shortLabel),
            ],
            onChanged: onSortChanged,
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
          padding: const EdgeInsets.only(
            left: AppSpacing.lg,
            right: AppSpacing.xs,
          ),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(Icons.search, size: 18, color: colors.textMuted),
              Expanded(
                child: TextField(
                  controller: controller,
                  textInputAction: TextInputAction.search,
                  // 手機上點輸入框外面預設不會收鍵盤；這裡收掉（包括點底部分頁）。
                  // 對搜尋框本身 unfocus。對 FocusScope 做的話，它還會記得搜尋框，
                  // 關掉選單時鍵盤會再彈出來。
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  style: AppText.body.copyWith(color: colors.text),
                  cursorColor: colors.accent,
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: '搜尋歌名',
                    hintStyle: AppText.body.copyWith(color: colors.textMuted),
                    contentPadding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.md,
                    ),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => controller.text.isEmpty
                    ? const SizedBox(width: AppSpacing.sm)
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
