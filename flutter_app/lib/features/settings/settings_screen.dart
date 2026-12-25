import 'package:flutter/services.dart' show appBuildName;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../domain/play_settings.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/play_settings_provider.dart';
import '../../widgets/widgets.dart';
import 'setting_row.dart';

/// 設定分頁（原型 `app/src/app/(tabs)/settings.tsx`）：同步、紀錄、資料、機廳四組。
///
/// 「伺服器」切換正在看的區域（跟首頁滑卡片一樣）；「登入並同步」進 `/sync`；「補抓遊玩
/// 次數」進 `/play-stats`；「歌曲資料」只顯示日期；「紀錄」組的設定兩區共用。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final region = ref.watch(netRegionProvider);
    final settings = ref.watch(playSettingsProvider).value;
    final notifier = ref.read(playSettingsProvider.notifier);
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
        _Group(
          title: '紀錄',
          rows: [
            _optionRow(
              context,
              '一天的起始時間',
              settings?.startHour,
              PlaySettings.hours,
              (hour) => '${hour.toString().padLeft(2, '0')}:00',
              (hour) => notifier.select(startHour: hour),
            ),
            _optionRow(
              context,
              '分場間隔',
              settings?.gapMinutes,
              PlaySettings.gaps,
              (minutes) => '$minutes 分鐘',
              (minutes) => notifier.select(gapMinutes: minutes),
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
        _Group(
          title: '機廳',
          rows: [
            SettingRow(
              label: '附近機廳',
              onTap: () => context.push(AppRoutes.arcades),
            ),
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

SettingRow _optionRow(
  BuildContext context,
  String label,
  int? value,
  List<int> options,
  String Function(int) format,
  Future<void> Function(int) select,
) => SettingRow(
  label: label,
  value: value == null ? '…' : format(value),
  onTap: value == null
      ? null
      : () async {
          final picked = await showOptionSheet<int>(
            context,
            title: label,
            minOptionWidth: 120,
            options: [for (final v in options) PickerOption(v, format(v))],
            value: value,
          );
          if (picked != null) await select(picked.$1);
        },
);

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
