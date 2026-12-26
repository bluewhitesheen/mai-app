/// App 的路由：6 個分頁（[StatefulShellRoute.indexedStack]，各分頁的
/// Navigator 和捲動位置會保留），外加 shell 外面、全螢幕推上去的 `/sync` 和
/// `/import`、`/song`。
///
/// 從 Expo 原型的 `app/src/app/_layout.tsx`、`(tabs)/_layout.tsx` 移植。
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/net/net_regions.dart';
import '../domain/rating.dart';
import '../domain/tab_preferences.dart';
import '../features/arcades/arcades_screen.dart';
import '../features/b50_image/b50_image_screen.dart';
import '../features/history/history_screen.dart';
import '../features/history/most_played_screen.dart';
import '../features/history/play_detail_screen.dart';
import '../features/home/home_screen.dart';
import '../features/import/chrome_guide_screen.dart';
import '../features/import/import_screen.dart';
import '../features/rating/rating_screen.dart';
import '../features/score_image/score_image_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/tab_settings_screen.dart';
import '../features/song_detail/song_detail_screen.dart';
import '../features/songs/songs_screen.dart';
import '../features/sync/net_login_screen.dart';
import '../features/sync/play_stats_screen.dart';
import '../features/sync/sync_screen.dart';
import 'shell.dart';

/// 路徑常數。要換頁一律用這裡的值，不要手寫字串。
abstract final class AppRoutes {
  static const home = '/';
  static const songs = '/songs';
  static const rating = '/rating';
  static const history = '/history';
  static const _playPath = 'play/:playId';

  static String playFor(NetRegion region, int id) => Uri(
    path: '$history/play/$id',
    queryParameters: {regionParam: region.name},
  ).toString();
  static const mostPlayed = '/most-played';
  static const settings = '/settings';
  static const arcades = '/arcades';
  static const tabs = '/settings/tabs';

  static String locationForTab(AppTab tab) => switch (tab) {
    AppTab.home => home,
    AppTab.songs => songs,
    AppTab.rating => rating,
    AppTab.history => history,
    AppTab.arcades => arcades,
    AppTab.settings => settings,
  };

  /// 同步頁，在分頁 shell 外面，用 `context.push(AppRoutes.sync)` 開。
  static const sync = '/sync';

  /// 同步頁裡開的 WebView 登入頁（[NetLoginScreen]）。要指定伺服器用
  /// [syncLoginFor]；沒帶 `region` 就是 [defaultNetRegion]。
  static const syncLogin = '/sync/login';

  /// 用 Chrome 書籤匯出的教學頁（[ChromeGuideScreen]）。
  static const syncChrome = '/sync/chrome';

  /// 預覽並分享 B50 圖片（[B50ImageScreen]），在分頁 shell 外面。用打開那一刻正在看
  /// 的那一區的成績。
  static const b50Image = '/b50-image';

  /// 成績圖在分頁 shell 外面，帶入開啟時歌曲頁所在的地區。
  static const scoreImage = '/score-image';

  static String scoreImageFor(NetRegion? region) => region == null
      ? scoreImage
      : Uri(
          path: scoreImage,
          queryParameters: {regionParam: region.name},
        ).toString();

  /// 一次補抓遊玩次數（[PlayStatsScreen]），從設定頁或最常玩開。
  static const playStats = '/play-stats';

  /// 確認並匯入分享進來的成績檔（[ImportScreen]），在分頁 shell 外面。收到檔案時由
  /// `MaiApp` 自動打開，其他地方不要開。
  static const importFile = '/import';

  /// 單曲頁（[SongDetailScreen]），在分頁 shell 外面。用 [songFor] 組出位置再
  /// `context.push`。
  static const song = '/song';

  /// [syncLogin]、[song] 的 query 參數名稱，值是 [NetRegion.name]。
  static const regionParam = 'region';

  /// 開 [region] 登入頁的位置，例如 `/sync/login?region=jp`。
  static String syncLoginFor(NetRegion region) => Uri(
    path: syncLogin,
    queryParameters: {regionParam: region.name},
  ).toString();

  /// [song] 的 query 參數名稱：歌曲 id、[ChartType.name]、[Difficulty.name]。
  static const songIdParam = 'id';
  static const chartTypeParam = 'type';
  static const difficultyParam = 'difficulty';

  /// 開 [songId] 這首歌在 [region] 的單曲頁，停在 [type]、[difficulty] 的譜面。
  /// 歌曲 id 是曲名，什麼字元都可能有，所以放在 query（[Uri] 會編碼），不放路徑。
  static String songFor({
    required NetRegion region,
    required String songId,
    required ChartType type,
    required Difficulty difficulty,
  }) => Uri(
    path: song,
    queryParameters: {
      regionParam: region.name,
      songIdParam: songId,
      chartTypeParam: type.name,
      difficultyParam: difficulty.name,
    },
  ).toString();

  /// 從位置讀出伺服器；沒帶或認不得就回 [defaultNetRegion]。
  static NetRegion regionOf(Uri location) =>
      netRegionByName(location.queryParameters[regionParam]) ??
      defaultNetRegion;
}

/// 建立 app 的 [GoRouter]。每次呼叫都是新的實例（測試各自建一份）。
GoRouter createAppRouter({String initialLocation = AppRoutes.home}) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  bool? startupFromHome;
  bool takeStartupTab() {
    final pending = startupFromHome == true;
    startupFromHome = false;
    return pending;
  }

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      startupFromHome ??= state.uri.toString() == AppRoutes.home;
      return null;
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => MainShell(
          navigationShell: navigationShell,
          takeStartupTab: takeStartupTab,
        ),
        branches: [
          for (final tab in AppTab.values)
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: AppRoutes.locationForTab(tab),
                  routes: [
                    if (tab == AppTab.history)
                      GoRoute(
                        path: AppRoutes._playPath,
                        builder: (context, state) => PlayDetailScreen(
                          region: AppRoutes.regionOf(state.uri),
                          playId: int.tryParse(
                            state.pathParameters['playId'] ?? '',
                          ),
                        ),
                      ),
                  ],
                  builder: (context, state) => switch (tab) {
                    AppTab.home => const HomeScreen(),
                    AppTab.songs => const SongsScreen(),
                    AppTab.rating => const RatingScreen(),
                    AppTab.history => const HistoryScreen(),
                    AppTab.arcades => const ArcadesScreen(),
                    AppTab.settings => const SettingsScreen(),
                  },
                ),
              ],
            ),
        ],
      ),
      GoRoute(
        path: AppRoutes.sync,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => MaterialPage(
          key: state.pageKey,
          // 原型是 modal；這裡全螢幕蓋住 tab bar，左上角是關閉鈕。
          fullscreenDialog: true,
          child: const SyncScreen(),
        ),
        routes: [
          GoRoute(
            path: 'login',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) =>
                NetLoginScreen(region: AppRoutes.regionOf(state.uri)),
          ),
          GoRoute(
            path: 'chrome',
            parentNavigatorKey: rootNavigatorKey,
            builder: (context, state) => const ChromeGuideScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.song,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final query = state.uri.queryParameters;
          return SongDetailScreen(
            region: AppRoutes.regionOf(state.uri),
            songId: query[AppRoutes.songIdParam] ?? '',
            type: ChartType.values.asNameMap()[query[AppRoutes.chartTypeParam]],
            difficulty: Difficulty.values
                .asNameMap()[query[AppRoutes.difficultyParam]],
          );
        },
      ),
      GoRoute(
        path: AppRoutes.b50Image,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const B50ImageScreen(),
      ),
      GoRoute(
        path: AppRoutes.scoreImage,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => ScoreImageScreen(
          region: netRegionByName(
            state.uri.queryParameters[AppRoutes.regionParam],
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.tabs,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const TabSettingsScreen(),
      ),
      GoRoute(
        path: AppRoutes.mostPlayed,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const MostPlayedScreen(),
      ),
      GoRoute(
        path: AppRoutes.playStats,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const PlayStatsScreen(),
      ),
      GoRoute(
        path: AppRoutes.importFile,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const ImportScreen(),
        ),
      ),
    ],
  );
}

/// App 唯一的 [GoRouter]。之後要依登入狀態 redirect 時，在這裡 watch 其他 provider。
final routerProvider = Provider<GoRouter>((ref) {
  final router = createAppRouter();
  ref.onDispose(router.dispose);
  return router;
});
