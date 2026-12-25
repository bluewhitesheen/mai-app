import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/tab_appearance.dart';
import '../../app/theme.dart';
import '../../domain/tab_preferences.dart';
import '../../providers/tab_preferences_provider.dart';
import '../../widgets/widgets.dart';

class TabSettingsScreen extends ConsumerWidget {
  const TabSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(tabPreferencesProvider).value;
    final notifier = ref.read(tabPreferencesProvider.notifier);
    final colors = MaiColors.of(context);
    final atMinimum = entries?.where((entry) => entry.visible).length == 2;

    return Scaffold(
      appBar: AppBar(title: const Text('底部分頁')),
      body: SafeArea(
        child: entries == null
            ? const Center(child: LoadingHint(loading: true, text: '載入中…'))
            : ReorderableListView.builder(
                padding: const EdgeInsets.all(AppSpacing.xl),
                buildDefaultDragHandles: false,
                onReorderItem: notifier.reorder,
                itemCount: entries.length,
                footer: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    if (atMinimum)
                      Text(
                        '除了設定，至少要顯示一個分頁。',
                        style: AppText.small.copyWith(color: colors.textMuted),
                      ),
                    OutlinedButton(
                      onPressed: notifier.reset,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                      ),
                      child: const Text('恢復預設'),
                    ),
                  ],
                ),
                itemBuilder: (context, index) {
                  final (:tab, :visible) = entries[index];
                  final locked =
                      tab == AppTab.settings || (visible && atMinimum);
                  return Row(
                    key: ValueKey(tab),
                    children: [
                      ReorderableDragStartListener(
                        index: index,
                        child: ColoredBox(
                          color: Colors.transparent,
                          child: SizedBox.square(
                            dimension: 44,
                            child: Icon(
                              Icons.drag_handle,
                              color: colors.textMuted,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SwitchListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          secondary: Icon(
                            tab.icon,
                            color: colors.textSecondary,
                          ),
                          title: Text(
                            tab.label,
                            style: AppText.body.copyWith(color: colors.text),
                          ),
                          value: visible,
                          onChanged: locked
                              ? null
                              : (value) => notifier.setVisible(tab, value),
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}
