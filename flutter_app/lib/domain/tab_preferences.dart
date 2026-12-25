enum AppTab { home, songs, rating, history, arcades, settings }

typedef TabPreference = ({AppTab tab, bool visible});

List<TabPreference> defaultTabPreferences() => [
  for (final tab in AppTab.values) (tab: tab, visible: true),
];

List<TabPreference> parseTabPreferences(String? stored) {
  final entries = <TabPreference>[];
  final seen = <AppTab>{};
  final tabs = AppTab.values.asNameMap();
  for (final raw in (stored ?? '').split(',')) {
    final token = raw.trim();
    final hidden = token.startsWith('-');
    final tab = tabs[hidden ? token.substring(1) : token];
    if (tab == null || !seen.add(tab)) continue;
    entries.add((tab: tab, visible: !hidden || tab == AppTab.settings));
  }

  final settingsIndex = entries.indexWhere(
    (entry) => entry.tab == AppTab.settings,
  );
  entries.insertAll(settingsIndex < 0 ? entries.length : settingsIndex, [
    for (final tab in AppTab.values)
      if (!seen.contains(tab)) (tab: tab, visible: true),
  ]);
  return entries.where((entry) => entry.visible).length < 2
      ? defaultTabPreferences()
      : entries;
}

String encodeTabPreferences(List<TabPreference> entries) => entries
    .map((entry) => '${entry.visible ? '' : '-'}${entry.tab.name}')
    .join(',');
