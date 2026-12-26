/// 玩家資料（玩家卡）和 app 設定的讀寫。
library;

import 'package:drift/drift.dart';

import '../../domain/play_settings.dart';
import '../../domain/song_filters.dart';
import '../../domain/tab_preferences.dart';
import '../net/net_regions.dart';
import 'app_database.dart';

part 'user_dao.g.dart';

/// `app_settings.key` 的值
abstract final class SettingKey {
  /// 同步頁選的伺服器，值是 [NetRegion.name]
  static const netRegion = 'net_region';

  static const startHour = 'day_start_hour';
  static const bottomTabs = 'bottom_tabs';

  /// 用行動數據下載封面，`1` 是開
  static const mobileCovers = 'mobile_covers';

  /// 歌曲頁的篩選選擇，值是 [SongFilters.encode]
  static const songFilters = 'song_filters';

  /// 上次線上檢查歌曲資料的結果，格式見 `catalog_update.dart`
  static const catalogCheck = 'catalog_check';

  /// 上次完整同步 [region] 時官方的最近遊玩紀錄，值見 `playlogFingerprint`
  static String syncedPlaylog(NetRegion region) =>
      'synced_playlog_${region.name}';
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
  Future<NetRegion?> savedNetRegion() async =>
      netRegionByName(await _setting(SettingKey.netRegion));

  Future<void> saveNetRegion(NetRegion region) =>
      _saveSetting(SettingKey.netRegion, region.name);

  Future<PlaySettings> savedPlaySettings() async =>
      PlaySettings.fromStored(await _setting(SettingKey.startHour));

  Future<void> saveStartHour(int hour) =>
      _saveSetting(SettingKey.startHour, '$hour');

  Future<List<TabPreference>> savedTabPreferences() async =>
      parseTabPreferences(await _setting(SettingKey.bottomTabs));

  Future<void> saveTabPreferences(List<TabPreference> entries) =>
      _saveSetting(SettingKey.bottomTabs, encodeTabPreferences(entries));

  Future<SongFilters> savedSongFilters() async =>
      SongFilters.fromStored(await _setting(SettingKey.songFilters));

  Future<void> saveSongFilters(SongFilters filters) =>
      _saveSetting(SettingKey.songFilters, filters.encode());

  Future<bool> savedMobileCovers() async =>
      await _setting(SettingKey.mobileCovers) == '1';

  Future<void> saveMobileCovers(bool value) =>
      _saveSetting(SettingKey.mobileCovers, value ? '1' : '0');

  Future<String?> savedCatalogCheck() => _setting(SettingKey.catalogCheck);

  Future<void> saveCatalogCheck(String value) =>
      _saveSetting(SettingKey.catalogCheck, value);

  Future<String?> savedSyncedPlaylog(NetRegion region) =>
      _setting(SettingKey.syncedPlaylog(region));

  /// null 是清掉，下次同步會重抓全部成績。
  Future<void> saveSyncedPlaylog(NetRegion region, String? value) =>
      _saveSetting(SettingKey.syncedPlaylog(region), value ?? '');

  Future<String?> _setting(String key) async => (await (select(
    appSettings,
  )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _saveSetting(String key, String value) => into(
    appSettings,
  ).insertOnConflictUpdate(AppSettingsCompanion.insert(key: key, value: value));
}
