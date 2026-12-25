import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/tab_preferences.dart';
import '../providers/tab_preferences_provider.dart';
import 'tab_appearance.dart';
import 'theme.dart';

/// 分頁的位置由使用者設定，branch 的順序由路由固定。
class MainShell extends ConsumerWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
    required this.takeStartupTab,
  });

  final StatefulNavigationShell navigationShell;
  final bool Function() takeStartupTab;

  void _onSelect(AppTab tab) {
    final index = tab.index;
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = MaiColors.of(context);
    final entries = ref.watch(tabPreferencesProvider).value;
    final visible = entries
        ?.where((entry) => entry.visible)
        .map((entry) => entry.tab)
        .toList();
    final current = AppTab.values[navigationShell.currentIndex];
    final selected = visible?.indexOf(current) ?? -1;
    final route = ModalRoute.of(context);
    if (current != AppTab.home) takeStartupTab();
    // 等上層頁面關掉，再切換底下的分頁。
    if (visible != null && route != null && route.isCurrent) {
      final useFirst = takeStartupTab() || selected < 0;
      if (useFirst && visible.first != current) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted && route.isCurrent) _onSelect(visible.first);
        });
      }
    }

    return Scaffold(
      body: navigationShell,
      // 上邊框要畫在前景：畫在背景會被 NavigationBar 自己的底色蓋掉。
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.border)),
        ),
        child: visible == null
            ? ColoredBox(
                color: colors.tabBar,
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    height: NavigationBarTheme.of(context).height ?? 80,
                  ),
                ),
              )
            : DefaultTextStyle.merge(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: NavigationBar(
                  selectedIndex: selected < 0 ? 0 : selected,
                  onDestinationSelected: (index) => _onSelect(visible[index]),
                  destinations: [
                    for (final tab in visible)
                      NavigationDestination(
                        key: ValueKey(tab),
                        icon: Icon(tab.icon),
                        selectedIcon: Icon(tab.selectedIcon),
                        label: tab.label,
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
