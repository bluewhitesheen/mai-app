import 'package:flutter/services.dart' show appBuildName;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/sessions.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../widgets/widgets.dart';
import 'setting_row.dart';

/// 設定分頁（原型 `app/src/app/(tabs)/settings.tsx`）：同步、紀錄、資料三組。
///
/// 「伺服器」切換正在看的區域（跟首頁滑卡片一樣）；「登入並同步」進 `/sync`；「補抓遊玩
/// 次數」進 `/play-stats`；「歌曲資料」只顯示日期；其他列是之後的功能，點了只顯示「之後加入」。列上的值是 app 現在實際的行為。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final region = ref.watch(netRegionProvider);
    final catalog = ref.watch(catalogMetaProvider);
    return AppScreen(
      title: '設定',
      children: [
        _Group(
          title: '同步',
          rows: [
            SettingRow(
              label: '伺服器',
              value: region.label,
              onTap: () => _pickRegion(context, ref, region),
            ),
            SettingRow(
              label: '登入並同步',
              value: '開啟',
              onTap: () => context.push(AppRoutes.sync),
            ),
            SettingRow(
              label: '補抓遊玩次數',
              value: '逐首抓取',
              onTap: () => context.push(AppRoutes.playStats),
            ),
          ],
        ),
        const _Group(
          title: '紀錄',
          rows: [
            // 熱力圖、每日首數現在以午夜換日（原型寫的 04:00 是之後的預設）。
            SettingRow.comingSoon(label: '一天的起始時間', value: '00:00'),
            SettingRow.comingSoon(
              label: '分場間隔',
              value: '$defaultSessionGapMin 分鐘',
            ),
          ],
        ),
        _Group(
          title: '資料',
          rows: [
            SettingRow(
              label: '歌曲資料日期',
              value: switch (catalog) {
                AsyncData(:final value) =>
                  value == null ? '沒有資料' : value.sourceDate ?? '未知',
                AsyncError() => '讀取失敗',
                _ => '…',
              },
            ),
            const SettingRow.comingSoon(label: '備份與還原'),
            const SettingRow.comingSoon(label: '清除本機資料'),
          ],
        ),
        Text(
          ['mai-app', ?appBuildName].join(' '),
          textAlign: TextAlign.center,
          style: AppText.small.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}

Future<void> _pickRegion(
  BuildContext context,
  WidgetRef ref,
  NetRegion region,
) async {
  final regions = ref.read(netRegionProvider.notifier);
  final picked = await showOptionSheet<NetRegion>(
    context,
    title: '伺服器',
    options: [for (final r in NetRegion.values) PickerOption(r, r.label)],
    value: region,
    // 一列一個，像清單。
    minOptionWidth: double.infinity,
  );
  if (picked != null) await regions.select(picked.$1);
}

/// 一組設定：卡片、標題、幾列 [SettingRow]。
class _Group extends StatelessWidget {
  const _Group({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      spacing: AppSpacing.xs,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.heading.copyWith(color: colors.text),
          ),
        ),
        ...rows,
      ],
    );
  }
}
