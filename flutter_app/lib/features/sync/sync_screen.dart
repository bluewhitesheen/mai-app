import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/net_session.dart';
import '../../domain/dates.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/net_session_provider.dart';
import '../../widgets/widgets.dart';

/// 同步頁（`/sync`，在分頁 shell 外面，全螢幕推上來）。
///
/// 目前（T12）只做到登入：未登入時先選伺服器（國際版／日版，T12b），
/// 按「登入 maimai DX NET」用選到的區域開 WebView（`/sync/login?region=…`），
/// 登入完成後回到這裡，顯示「已登入」、session 的區域和讀到的 cookie 名稱
/// （不顯示值）。已登入時不能切換區域，要換先「清除」；不做同時登入兩區。
/// 抓成績是 T13 以後的事。
class SyncScreen extends ConsumerWidget {
  const SyncScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(netSessionProvider);
    final region = ref.watch(activeNetRegionProvider);
    void openLogin() => context.push(AppRoutes.syncLoginFor(region));
    return Scaffold(
      appBar: AppBar(title: const Text('同步 maimai DX NET')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          children: [
            if (session == null)
              _LoggedOutCard(
                region: region,
                onRegionChanged: ref.read(netRegionProvider.notifier).select,
                onLogin: openLogin,
              )
            else
              _LoggedInCard(
                session: session,
                onRelogin: openLogin,
                onClear: () => ref.read(netSessionProvider.notifier).clear(),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoggedOutCard extends StatelessWidget {
  const _LoggedOutCard({
    required this.region,
    required this.onRegionChanged,
    required this.onLogin,
  });

  final NetRegion region;
  final ValueChanged<NetRegion> onRegionChanged;
  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      children: [
        Icon(Icons.login, size: 40, color: colors.textMuted),
        Text(
          '尚未登入',
          textAlign: TextAlign.center,
          style: AppText.heading.copyWith(color: colors.text),
        ),
        Text('伺服器', style: AppText.small.copyWith(color: colors.textSecondary)),
        Segmented<NetRegion>(
          value: region,
          onChanged: onRegionChanged,
          options: [
            for (final r in NetRegion.values) SegmentOption(r, r.label),
          ],
        ),
        Text(
          '在官方網站登入 maimai DX NET（${region.label}）後，'
          'app 會讀取登入資訊。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textSecondary),
        ),
        Text(
          '抓取成績還在開發中，目前 app 裡的資料都是假資料。',
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
        FilledButton.icon(
          onPressed: onLogin,
          icon: const Icon(Icons.open_in_browser),
          label: const Text('登入 maimai DX NET'),
        ),
      ],
    );
  }
}

class _LoggedInCard extends StatelessWidget {
  const _LoggedInCard({
    required this.session,
    required this.onRelogin,
    required this.onClear,
  });

  final NetSession session;
  final VoidCallback onRelogin;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final names = session.cookieNames;
    final detail = AppText.small.copyWith(color: colors.textSecondary);
    return AppCard(
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            Icon(Icons.check_circle, color: colors.positive),
            Expanded(
              child: Text(
                '已登入',
                style: AppText.heading.copyWith(color: colors.text),
              ),
            ),
            Pill(label: session.region.label, tone: PillTone.positive),
          ],
        ),
        // 登入中的區域固定是 session 的區域；要換區域先清除再選。
        Text(
          '伺服器 ${session.region.label}（${session.region.host}），'
          '要換伺服器請先清除。',
          style: detail,
        ),
        Text('登入時間 ${hhmm(session.loggedInAt)}', style: detail),
        Text(
          'Cookie ${session.cookies.length} 個（名稱 ${names.length} 種）',
          style: detail.merge(AppText.number),
        ),
        // 只列名稱；值是登入憑證，不顯示。
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [for (final name in names) Pill(label: name)],
        ),
        Text(
          '抓取成績還在開發中，登入資訊只放在記憶體，關掉 app 就會清掉。',
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
        Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onClear,
                child: const Text('清除'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: onRelogin,
                child: const Text('重新登入'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
