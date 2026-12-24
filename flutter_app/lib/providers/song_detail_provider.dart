import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/domain_mapping.dart';
import '../data/net/net_regions.dart';
import '../domain/song_detail.dart';
import 'database_provider.dart';
import 'user_data_provider.dart';

/// 哪一區的哪一首歌（`songs.id`）。
typedef SongKey = ({NetRegion region, String songId});

/// 單曲頁的資料；歌曲資料裡沒有這首歌是 null。
///
/// 跟著 [regionUserDataProvider]：那一區同步完、或歌曲資料更新後會重讀，重讀時
/// `value` 還是上一次的。
final songDetailProvider = FutureProvider.autoDispose
    .family<SongDetail?, SongKey>((ref, key) async {
      final db = ref.watch(appDatabaseProvider);
      final data = await ref.watch(regionUserDataProvider(key.region).future);
      final song = await db.catalogDao.songWithCharts(key.region, key.songId);
      if (song == null) return null;
      return buildSongDetail(
        songInfoOf(song),
        bestRecords: data.bestRecords,
        plays: data.plays,
        hasRecords: data.hasRecords,
      );
    }, retry: (_, _) => null);
