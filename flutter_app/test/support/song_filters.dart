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

/// 選等級：[label] 是選單裡的字，例如 `全部`、`13+`。
Future<void> selectSongLevel(WidgetTester tester, String label) async {
  await openLevelSheet(tester);
  await tapSheetOption(tester, label);
}

/// 選難度：[label] 是難度名稱，例如 `BASIC`、`Re:MASTER`。
Future<void> selectSongDifficulty(WidgetTester tester, String label) async {
  await openDifficultySheet(tester);
  await tapSheetOption(tester, label);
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
