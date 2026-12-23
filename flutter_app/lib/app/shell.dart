import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// 一個底部分頁的外觀。順序要和 router 的 branches 一致。
class _Tab {
  const _Tab(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

// 對應原型的 Ionicons：home / musical-notes / bar-chart / time / settings。
const _tabs = [
  _Tab('首頁', Icons.home_outlined, Icons.home),
  _Tab('歌曲', Icons.library_music_outlined, Icons.library_music),
  _Tab('Rating', Icons.bar_chart_outlined, Icons.bar_chart),
  _Tab('紀錄', Icons.schedule_outlined, Icons.schedule),
  _Tab('設定', Icons.settings_outlined, Icons.settings),
];

/// 分頁 shell：上面是目前分頁（[navigationShell]），下面是 [NavigationBar]。
class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) {
    // 點目前所在的分頁 → 回到該分頁的起始位置（之後分頁裡有子頁面時有用）。
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Scaffold(
      body: navigationShell,
      // NavigationBar 本身沒有上邊框，包一層做出原型 tab bar 的 border。
      // 要畫在前景：畫在背景的話會被 NavigationBar 自己的底色蓋掉。
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.border)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onSelect,
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.selectedIcon),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
