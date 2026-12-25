import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../providers/cover_provider.dart';

/// 「用行動數據下載封面」的開關，設定頁和同步頁共用。
class MobileCoversSwitch extends ConsumerWidget {
  const MobileCoversSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(mobileCoversProvider).value;
    // 放在有底色的卡片裡，要自己一層 Material 才看得到點擊效果。
    return Material(
      type: MaterialType.transparency,
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          '用行動數據下載封面',
          style: AppText.body.copyWith(color: MaiColors.of(context).text),
        ),
        value: value ?? false,
        onChanged: value == null
            ? null
            : ref.read(mobileCoversProvider.notifier).select,
      ),
    );
  }
}
