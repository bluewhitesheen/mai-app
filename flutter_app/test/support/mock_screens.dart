// 用假資料（mock_data.dart）建的畫面：畫面本身的排版測試不經過資料庫。
// 還是要包在 ProviderScope 裡（畫面是 Consumer），用 app_overrides.dart 的
// withTestProviders。
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/data/net/player_images.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_trend.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/providers/net_region_provider.dart';
import 'package:mai_app/providers/user_data_provider.dart';

import 'app_overrides.dart';
import 'mock_data.dart' as mock;

/// 有成績、有遊玩紀錄的假使用者資料。
UserData mockUserData() => UserData(
  region: NetRegion.intl,
  hasRecords: true,
  player: mock.player,
  charts: mock.charts,
  bestRecords: mock.bestRecords,
  plays: mock.plays,
  ratingSnapshots: mock.ratingSnapshots,
);

/// 歌曲頁：21 個 MASTER 譜面，CHAOS 沒成績。
SongsScreen mockSongsScreen() =>
    SongsScreen(charts: mock.charts, records: mock.recordByChartId);

/// Rating 頁：沒給的用假資料。
RatingScreen mockRatingScreen({
  List<BestRecord>? records,
  List<RatingSnapshot>? snapshots,
  DateTime? now,
}) => RatingScreen(
  records: records ?? mock.bestRecords,
  snapshots: snapshots ?? mock.ratingSnapshots,
  now: now,
);

/// 首頁：國際版是假資料，日版沒同步過。資料一開始就在，不用等。
Widget mockHomeScreen({DateTime? now, PlayerImageStore? images}) =>
    ProviderScope(
      overrides: [
        ...testAppOverrides(images: images),
        netRegionReadyProvider.overrideWithValue(const AsyncData(null)),
        regionUserDataProvider.overrideWith(
          (ref, region) => region == NetRegion.intl
              ? mockUserData()
              : UserData(
                  region: region,
                  hasRecords: false,
                  player: null,
                  charts: const [],
                  bestRecords: const [],
                  plays: const [],
                  ratingSnapshots: const [],
                ),
        ),
      ],
      child: HomeScreen(now: now),
    );

HistoryScreen mockHistoryScreen({DateTime? now}) =>
    HistoryScreen(now: now, data: mockUserData());
