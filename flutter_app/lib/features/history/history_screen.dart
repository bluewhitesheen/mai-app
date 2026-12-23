import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/mock.dart' as mock;
import '../../domain/history.dart';
import '../../domain/sessions.dart';
import '../../widgets/widgets.dart';
import 'session_card.dart';

/// 紀錄分頁（原型 `app/src/app/(tabs)/history.tsx`）：近 7 天統計卡，
/// 下面是場次清單（新的在前）。目前用 `mock.dart` 的假資料，T18 換成真資料。
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, this.now});

  /// 「近 7 天」的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final now = this.now ?? DateTime.now();
    final sessions = splitSessions(mock.plays);
    final summary = summarizeHistory(sessions, now: now);

    return AppScreen(
      title: '紀錄',
      // 場次可能很多（真資料會累積好幾年），用 lazy 清單。
      itemCount: sessions.length,
      itemBuilder: (context, i) => Padding(
        padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.lg),
        child: SessionCard(key: ValueKey(sessions[i].id), session: sessions[i]),
      ),
      children: [
        _SummaryCard(summary: summary),
        if (sessions.isEmpty) const _EmptyHint(),
      ],
    );
  }
}

/// 最上面的統計卡：近 7 天幾場、遊玩幾首、總場次。
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final HistorySummary summary;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      children: [
        Row(
          children: [
            _Stat(label: '近 7 天', value: '${summary.recentSessions} 場'),
            _Stat(label: '遊玩', value: '${summary.recentPlays} 首'),
            _Stat(label: '總場次', value: '${summary.totalSessions}'),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Expanded(
      child: Column(
        spacing: 2,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.number.copyWith(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.text,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.small.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Text(
        '還沒有遊玩紀錄。同步後會依時間分成一場一場。',
        textAlign: TextAlign.center,
        style: AppText.small.copyWith(color: colors.textMuted),
      ),
    );
  }
}
