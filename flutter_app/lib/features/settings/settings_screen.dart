import 'package:flutter/services.dart' show appBuildName;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../data/songs/catalog_update.dart';
import '../../domain/play_settings.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/catalog_update_provider.dart';
import '../../providers/play_settings_provider.dart';
import '../../widgets/widgets.dart';
import 'mobile_covers_switch.dart';
import 'setting_row.dart';

/// 設定分頁（原型 `app/src/app/(tabs)/settings.tsx`）：同步、紀錄、封面、資料、外觀五組。
///
/// 看哪一區在首頁或同步頁切換，這裡不放。「登入並同步」進 `/sync`；「補抓遊玩
/// 次數」進 `/play-stats`；「歌曲資料日期」點了馬上檢查更新；「紀錄」組的設定兩區共用。
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final settings = ref.watch(playSettingsProvider).value;
    final notifier = ref.read(playSettingsProvider.notifier);
    final catalog = ref.watch(catalogMetaProvider);
    final checking = ref.watch(catalogUpdateProvider).isLoading;
    Future<void> checkCatalog() async {
      final status = await ref.read(catalogUpdateProvider.notifier).check();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(switch (status) {
              CatalogUpdateStatus.updated => '歌曲資料已更新',
              CatalogUpdateStatus.upToDate => '歌曲資料已是最新',
              CatalogUpdateStatus.failed => '歌曲資料更新失敗，請稍後再試',
            }),
          ),
        );
    }

    return AppScreen(
      title: '設定',
      children: [
        _Group(
          title: '同步',
          rows: [
            SettingRow(
              label: '登入並同步',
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
          ],
        ),
        const _Group(title: '封面', rows: [MobileCoversSwitch()]),
        _Group(
          title: '資料',
          rows: [
            SettingRow(
              label: '歌曲資料日期',
              onTap: checking ? null : checkCatalog,
              value: switch (catalog) {
                _ when checking => '檢查中…',
                AsyncData(:final value) =>
                  value == null ? '沒有資料' : value.sourceDate ?? '未知',
                AsyncError() => '讀取失敗',
                _ => '…',
              },
            ),
          ],
        ),
        _Group(
          title: '外觀',
          rows: [
            SettingRow(
              label: '底部分頁',
              onTap: () => context.push(AppRoutes.tabs),
            ),
          ],
        ),
        Text(
          ['星軌', ?appBuildName].join(' '),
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
