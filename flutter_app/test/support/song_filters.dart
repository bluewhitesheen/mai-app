// 歌曲頁的難度、等級選單：點按鈕拉出 bottom sheet，再點選項。
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/features/songs/songs_screen.dart';

/// 選單裡的選項（`全部`、`13+`、`MASTER`…）。
Finder sheetOption(String label) =>
    find.descendant(of: find.byType(BottomSheet), matching: find.text(label));

/// 打開等級選單（不選）。
Future<void> openLevelSheet(WidgetTester tester) async {
  await tester.tap(find.byKey(songsLevelPickerKey));
  await tester.pumpAndSettle();
}

/// 打開難度選單（不選）。
Future<void> openDifficultySheet(WidgetTester tester) async {
  await tester.tap(find.byKey(songsDifficultyPickerKey));
  await tester.pumpAndSettle();
}

/// 在已經打開的選單裡點 [label]。
Future<void> tapSheetOption(WidgetTester tester, String label) async {
  final option = sheetOption(label);
  await tester.ensureVisible(option);
  await tester.pumpAndSettle();
  await tester.tap(option);
  await tester.pumpAndSettle();
}

/// 關掉選單。
Future<void> closeSheet(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(BottomSheet))).pop();
  await tester.pumpAndSettle();
}

/// 在打開的多選選單裡清除，再只選 [label]（null 就是全部），然後關掉。
Future<void> _selectOnly(WidgetTester tester, String? label) async {
  await tapSheetOption(tester, '清除');
  if (label != null) await tapSheetOption(tester, label);
  await closeSheet(tester);
}

/// 只選這個等級，例如 `13+`；null 是全部。
Future<void> selectSongLevel(WidgetTester tester, String? label) async {
  await openLevelSheet(tester);
  await _selectOnly(tester, label);
}

/// 只選這個難度，例如 `BASIC`、`Re:MASTER`；null 是全部。
Future<void> selectSongDifficulty(WidgetTester tester, String? label) async {
  await openDifficultySheet(tester);
  await _selectOnly(tester, label);
}

/// 選 MASTER、13+（預設是全部難度、全部等級）。
Future<void> selectMaster13Plus(WidgetTester tester) async {
  await selectSongDifficulty(tester, 'MASTER');
  await selectSongLevel(tester, '13+');
}

/// 關掉「隱藏未遊玩」（有成績時預設開）。
Future<void> showUnplayed(WidgetTester tester) async {
  await tester.tap(find.text('隱藏未遊玩'));
  await tester.pumpAndSettle();
}

/// 選單裡依序列出的選項文字。
List<String> sheetOptionLabels(WidgetTester tester) => [
  for (final t in tester.widgetList<Text>(
    find.descendant(of: find.byType(BottomSheet), matching: find.byType(Text)),
  ))
    t.data!,
];
