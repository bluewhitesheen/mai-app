import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../domain/completion.dart';
import '../../domain/dates.dart';
import '../../domain/heatmap.dart';
import '../../domain/rating.dart';
import '../../domain/sessions.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'heatmap_card.dart';
import 'latest_session_card.dart';
import 'player_card.dart';

/// 首頁分頁（原型 `app/src/app/(tabs)/index.tsx`）：玩家卡、每日遊玩熱力圖、
/// 最近一次遊玩。資料從 [userDataProvider] 讀；沒同步過成績時顯示
/// [SyncPrompt]，引導去同步。
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.now, this.data});

  /// 「今天」的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  /// 玩家資料；null 讀 [userDataProvider]。測試用。
  final UserData? data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void openSync() => context.push(AppRoutes.sync);
    void openHistory() => context.go(AppRoutes.history);
    final trailing = _SyncIconButton(onPressed: openSync);

    final async = data != null ? AsyncData(data!) : ref.watch(userDataProvider);
    final d = async.value;
    if (d == null) {
      return AppScreen(
        title: 'mai-app',
        trailing: trailing,
        children: [
          LoadingHint(
            loading: !async.hasError,
            text: async.hasError ? '讀取資料失敗，請重新開啟 app 再試一次' : '載入中…',
          ),
        ],
      );
    }

    final now = this.now ?? DateTime.now();
    final sessions = splitSessions(d.plays);
    final heatmap = buildHeatmap(d.plays, today: now);
    final todayCount = dailyPlayCounts(d.plays)[dateOnly(now)] ?? 0;

    return AppScreen(
      title: 'mai-app',
      trailing: trailing,
      children: [
        if (d.hasRecords || d.player != null)
          PlayerCard(
            player: d.player,
            stats: d.hasRecords
                ? PlayerStats(
                    b50: computeB50(d.bestRecords),
                    ap: apCompletion(d.bestRecords),
                    sss: sssCompletion(d.charts, d.bestRecords),
                  )
                : null,
            lastSync: d.lastSync,
            now: now,
            onSync: openSync,
          ),
        if (!d.hasRecords)
          SyncPrompt(
            regionLabel: d.region.label,
            message: '登入 maimai DX NET 抓取成績後，這裡會顯示 Rating 和完成度。',
            onSync: openSync,
          ),
        HeatmapCard(
          heatmap: heatmap,
          todayCount: todayCount,
          totalCount: d.plays.length,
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
