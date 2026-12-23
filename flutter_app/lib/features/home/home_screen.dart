import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/mock.dart' as mock;
import '../../domain/completion.dart';
import '../../domain/dates.dart';
import '../../domain/heatmap.dart';
import '../../domain/rating.dart';
import '../../domain/sessions.dart';
import '../../widgets/widgets.dart';
import 'heatmap_card.dart';
import 'latest_session_card.dart';
import 'player_card.dart';

/// 首頁分頁（原型 `app/src/app/(tabs)/index.tsx`）：玩家卡、每日遊玩熱力圖、
/// 最近一次遊玩。目前用 `mock.dart` 的假資料，T17 換成資料庫。
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.now});

  /// 「今天」的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final now = this.now ?? DateTime.now();
    final b50 = computeB50(mock.bestRecords);
    final sessions = splitSessions(mock.plays);
    final heatmap = buildHeatmap(mock.plays, today: now);
    final todayCount = dailyPlayCounts(mock.plays)[dateOnly(now)] ?? 0;

    void openSync() => context.push(AppRoutes.sync);
    void openHistory() => context.go(AppRoutes.history);

    return AppScreen(
      title: 'mai-app',
      trailing: _SyncIconButton(onPressed: openSync),
      children: [
        PlayerCard(
          player: mock.player,
          b50: b50,
          ap: apCompletion(mock.bestRecords),
          sss: sssCompletion(mock.charts, mock.bestRecords),
          now: now,
          onSync: openSync,
        ),
        HeatmapCard(
          heatmap: heatmap,
          todayCount: todayCount,
          totalCount: mock.plays.length,
          onOpenHistory: openHistory,
        ),
        if (sessions.isNotEmpty)
          LatestSessionCard(
            session: sessions.first,
            now: now,
            onTap: openHistory,
          ),
      ],
    );
  }
}

/// 標題列右邊的圓形同步按鈕。
class _SyncIconButton extends StatelessWidget {
  const _SyncIconButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: '同步成績',
      icon: const Icon(Icons.sync, size: 20),
      style: IconButton.styleFrom(
        foregroundColor: colors.text,
        backgroundColor: colors.surfaceAlt,
        side: BorderSide(color: colors.border),
        fixedSize: const Size.square(44),
        minimumSize: const Size.square(44),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}
