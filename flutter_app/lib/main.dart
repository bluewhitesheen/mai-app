import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'providers/catalog_provider.dart';
import 'providers/import_provider.dart';
import 'providers/ota_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // targetSdk 36 在 Android 15+ 本來就強制 edge-to-edge；這裡讓 Android 10～14
  // 也一樣，系統列的樣式（maiSystemUiOverlayStyle）在各版本才會一致。
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(child: MaiApp()));
}

/// App 唯一支援的語系：繁體中文（台灣）。
const Locale maiLocale = Locale.fromSubtags(
  languageCode: 'zh',
  scriptCode: 'Hant',
  countryCode: 'TW',
);

class MaiApp extends ConsumerWidget {
  const MaiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 一啟動就在背景匯入內建歌曲資料（不擋畫面；要歌曲資料的頁面自己顯示載入中）。
    ref.listen(catalogImportProvider, (_, _) {});
    // 內建的匯入完再看有沒有更新的歌曲資料（每天最多一次，也在背景）。
    ref.listen(otaCheckProvider, (_, _) {});
    // 收到分享進來的成績檔就打開匯入頁（app 可能就是被分享打開的）。匯入頁開著時
    // 狀態不會是 null，又收到新檔只換內容，不會再開一頁。
    ref.listen(importProvider, (previous, next) {
      if (previous == null && next != null) {
        ref.read(routerProvider).push(AppRoutes.importFile);
      }
    });
    return MaterialApp.router(
      title: 'mai-app',
      debugShowCheckedModeBanner: false,
      theme: buildMaiTheme(),
      themeMode: ThemeMode.dark,
      // 固定繁中（台灣）：Material 字串用繁中，CJK 字形也挑繁中變體。
      // material_ui 的 GlobalMaterialLocalizations.delegates 已含
      // Material、Cupertino、Widgets 三組，不用另外 import flutter_localizations。
      locale: maiLocale,
      supportedLocales: const [maiLocale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(routerProvider),
      // 包在所有頁面外面：Flutter 會拿導覽列位置的 AnnotatedRegion 設定 Android
      // 導覽列，有 AppBar 的頁面則由 AppBar 決定狀態列（兩者都是淺色圖示）。
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: maiSystemUiOverlayStyle,
        child: child!,
      ),
    );
  }
}
