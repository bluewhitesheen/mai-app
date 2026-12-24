/// 玩家資料（玩家卡）和 app 設定的讀寫。
library;

import 'package:drift/drift.dart';

import '../net/net_regions.dart';
import 'app_database.dart';

part 'user_dao.g.dart';

/// `app_settings.key` 的值
abstract final class SettingKey {
  /// 同步頁選的伺服器，值是 [NetRegion.name]
  static const netRegion = 'net_region';
}

@DriftAccessor(tables: [PlayerProfiles, AppSettings])
class UserDao extends DatabaseAccessor<AppDatabase> with _$UserDaoMixin {
  UserDao(super.attachedDatabase);

  /// [region] 的玩家資料；還沒抓過是 null
  Future<DbPlayerProfile?> playerProfile(NetRegion region) => (select(
    playerProfiles,
  )..where((p) => p.region.equals(region.name))).getSingleOrNull();

  /// 寫入（或換掉）[region] 的玩家資料
  Future<void> savePlayerProfile({
    required NetRegion region,
    required String name,
    required String? title,
    required int officialRating,
    required DateTime fetchedAt,
  }) => into(playerProfiles).insertOnConflictUpdate(
    // title 是 null 也要寫進去，不然會留著舊的稱號
    PlayerProfilesCompanion.insert(
      region: region.name,
      name: name,
      title: Value(title),
      officialRating: officialRating,
      fetchedAt: fetchedAt,
    ),
  );

  /// 存下來的伺服器；沒存過、或值認不得是 null
  Future<NetRegion?> savedNetRegion() async {
    final row = await (select(
      appSettings,
    )..where((s) => s.key.equals(SettingKey.netRegion))).getSingleOrNull();
    return netRegionByName(row?.value);
  }

  Future<void> saveNetRegion(NetRegion region) => into(appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          key: SettingKey.netRegion,
          value: region.name,
        ),
      );
}
