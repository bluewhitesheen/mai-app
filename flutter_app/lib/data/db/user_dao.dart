/// 玩家資料（玩家卡）和 app 設定的讀寫。
library;

import 'package:drift/drift.dart';

import '../../domain/play_settings.dart';
import '../net/net_regions.dart';
import '../ota/ota_manifest.dart';
import 'app_database.dart';

part 'user_dao.g.dart';

/// `app_settings.key` 的值
abstract final class SettingKey {
  /// 同步頁選的伺服器，值是 [NetRegion.name]
  static const netRegion = 'net_region';

  static const startHour = 'day_start_hour';
  static const gapMinutes = 'session_gap_minutes';

  /// 上次檢查 OTA 版本檔的時間（失敗也算），值是 UTC 的 ISO 8601
  static const otaCheckedAt = 'ota_checked_at';

  /// 版本檔給的封面 `baseUrl`；空字串表示封面停用
  static const otaCoversBaseUrl = 'ota_covers_base_url';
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

  Future<PlaySettings> savedPlaySettings() async => PlaySettings.fromStored(
    await _setting(SettingKey.startHour),
    await _setting(SettingKey.gapMinutes),
  );

  Future<void> saveStartHour(int hour) =>
      _saveSetting(SettingKey.startHour, '$hour');

  Future<void> saveGapMinutes(int minutes) =>
      _saveSetting(SettingKey.gapMinutes, '$minutes');

  /// 距離上次檢查 OTA 滿 [interval] 就把現在記成檢查時間、回 true；還沒滿回
  /// false。讀和寫在同一個交易裡，同時呼叫兩次只有一次拿到 true。
  ///
  /// 上次的時間比現在晚（裝置時鐘被往回調）或讀不懂，當作該檢查了，不然可能
  /// 永遠等不到。[now] 在交易裡才呼叫，時間順序才會和寫入順序一致。
  Future<bool> claimOtaCheck({
    required Duration interval,
    DateTime Function() now = DateTime.now,
  }) => transaction(() async {
    final last = DateTime.tryParse(
      await _setting(SettingKey.otaCheckedAt) ?? '',
    );
    final current = now();
    if (last != null &&
        !last.isAfter(current) &&
        current.difference(last) < interval) {
      return false;
    }
    await _saveSetting(
      SettingKey.otaCheckedAt,
      current.toUtc().toIso8601String(),
    );
    return true;
  });

  /// 最近一次版本檔的封面設定。整個是 null 表示還沒收過；`covers` 是 null
  /// 表示收過，而且封面停用。
  Future<({OtaCovers? covers})?> savedOtaCovers() async {
    final value = await _setting(SettingKey.otaCoversBaseUrl);
    if (value == null) return null;
    return (
      covers: value.isEmpty ? null : OtaCovers(baseUrl: Uri.parse(value)),
    );
  }

  /// 存版本檔的封面設定；null 是停用
  Future<void> saveOtaCovers(OtaCovers? covers) =>
      _saveSetting(SettingKey.otaCoversBaseUrl, '${covers?.baseUrl ?? ''}');

  Future<String?> _setting(String key) async =>
      (await (select(
        appSettings,
      )..where((s) => s.key.equals(key))).getSingleOrNull())?.value;

  Future<void> _saveSetting(String key, String value) => into(appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
}
