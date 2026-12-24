import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_playlog_fetcher.dart';
import '../../domain/history.dart';
import '../../domain/sessions.dart';
import '../../providers/play_settings_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'session_card.dart';

/// 紀錄分頁（原型 `app/src/app/(tabs)/history.tsx`）：近 7 天統計卡，
/// 下面是場次清單（新的在前）。資料從 [userDataProvider] 讀。
/// 遊玩紀錄跟著「同步」一起抓；官方只留最近 50 筆，要定期同步才會完整。
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.now, this.data});

  /// 「近 7 天」的基準；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  /// 玩家資料；null 讀 [userDataProvider]。測試用。
  final UserData? data;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// 展開的場次（[Session.id]）。放在這裡，卡片捲出畫面再回來還是展開的。
  final _expanded = <String>{};

  void _toggle(String id) => setState(() {
    if (!_expanded.remove(id)) _expanded.add(id);
  });

  @override
  Widget build(BuildContext context) {
    final async = widget.data != null
        ? AsyncData(widget.data!)
        : ref.watch(userDataProvider);
    final d = async.value;
    final settings = ref.watch(playSettingsProvider).value;
    final mostPlayed = TextButton(
      onPressed: () => context.push(AppRoutes.mostPlayed),
      child: const Text('最常玩'),
    );
    if (d == null || settings == null) {
      return AppScreen(
        title: '紀錄',
        trailing: mostPlayed,
        children: [
          LoadingHint(
            loading: !async.hasError,
            text: async.hasError ? '讀取紀錄失敗，請重新開啟 app 再試一次' : '載入紀錄…',
          ),
        ],
      );
    }
    final now = widget.now ?? DateTime.now();
    final sessions = splitSessions(d.plays, gapMinutes: settings.gapMinutes);
    final summary = summarizeHistory(sessions, now: now);

    return AppScreen(
      title: '紀錄',
      tag: Pill(label: d.region.label),
      trailing: mostPlayed,
      // 場次可能很多（真資料會累積好幾年），用 lazy 清單。
      itemCount: sessions.length,
      itemBuilder: (context, i) {
        final session = sessions[i];
        return Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.lg),
          child: SessionCard(
            key: ValueKey(session.id),
            session: session,
            startHour: settings.startHour,
            region: d.region,
            expanded: _expanded.contains(session.id),
            onToggle: () => _toggle(session.id),
          ),
        );
      },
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
        Text(
          '官方只提供最近 $netPlaylogLimit 筆，要定期同步才會完整。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: MaiColors.of(context).textMuted),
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
        '還沒有遊玩紀錄。到同步頁按「同步」，會一起抓最近的遊玩紀錄。',
        textAlign: TextAlign.center,
        style: AppText.small.copyWith(color: colors.textMuted),
      ),
    );
  }
}
