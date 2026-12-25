import 'package:material_ui/material_ui.dart';

import '../domain/tab_preferences.dart';

extension AppTabAppearance on AppTab {
  (String, IconData, IconData) get _appearance => switch (this) {
    AppTab.home => ('首頁', Icons.home_outlined, Icons.home),
    AppTab.songs => ('歌曲', Icons.library_music_outlined, Icons.library_music),
    AppTab.rating => ('Rating', Icons.bar_chart_outlined, Icons.bar_chart),
    AppTab.history => ('紀錄', Icons.schedule_outlined, Icons.schedule),
    AppTab.arcades => ('機廳', Icons.place_outlined, Icons.place),
    AppTab.settings => ('設定', Icons.settings_outlined, Icons.settings),
  };

  String get label => _appearance.$1;
  IconData get icon => _appearance.$2;
  IconData get selectedIcon => _appearance.$3;
}
