// 用假資料（mock.dart）建的畫面：畫面本身的排版測試不經過資料庫。
// 還是要包在 ProviderScope 裡（畫面是 Consumer），用 app_overrides.dart 的
// withTestProviders。
import 'package:mai_app/data/mock.dart' as mock;
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/rating_trend.dart';
import 'package:mai_app/features/history/history_screen.dart';
import 'package:mai_app/features/home/home_screen.dart';
import 'package:mai_app/features/rating/rating_screen.dart';
import 'package:mai_app/features/songs/songs_screen.dart';
import 'package:mai_app/providers/user_data_provider.dart';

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

HomeScreen mockHomeScreen({DateTime? now}) =>
    HomeScreen(now: now, data: UserData.sample());

HistoryScreen mockHistoryScreen({DateTime? now}) =>
    HistoryScreen(now: now, data: UserData.sample());
