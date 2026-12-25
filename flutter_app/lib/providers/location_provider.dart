import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const MethodChannel _channel = MethodChannel('dev.yajusenpai.maiapp/location');

/// 目前位置。只拿來算距離，不要存進資料庫、寫進 log 或傳出去。
typedef GeoPoint = ({double lat, double lng});

/// 拿不到位置的原因。
enum LocationFailure {
  /// 使用者沒有給定位權限。
  denied,

  /// 手機的定位功能關著。
  disabled,

  /// 等太久、上一次還沒結束，或這個平台沒有做（iOS）。
  unavailable,
}

class LocationException implements Exception {
  const LocationException(this.failure);

  final LocationFailure failure;

  @override
  String toString() => 'LocationException(${failure.name})';
}

/// 取一次目前位置，需要時會跳出權限詢問。只能在使用者按按鈕時呼叫。
/// 拿不到就丟 [LocationException]。原生端是 `LocationChannel.kt`。
final currentLocationProvider = Provider<Future<GeoPoint> Function()>(
  (ref) => _currentLocation,
);

/// 用地圖 app 或瀏覽器打開 `https://www.google.com/maps/` 開頭的網址；打不開回 false。
final openMapProvider = Provider<Future<bool> Function(Uri url)>(
  (ref) => _openMap,
);

Future<GeoPoint> _currentLocation() async {
  try {
    final result = await _channel.invokeMapMethod<String, double>('current');
    final lat = result?['lat'];
    final lng = result?['lng'];
    if (lat != null && lng != null) return (lat: lat, lng: lng);
  } on MissingPluginException {
    // iOS、測試
  } on PlatformException catch (e) {
    throw LocationException(
      LocationFailure.values.asNameMap()[e.code] ?? LocationFailure.unavailable,
    );
  }
  throw const LocationException(LocationFailure.unavailable);
}

Future<bool> _openMap(Uri url) async {
  try {
    return await _channel.invokeMethod<bool>('openMap', url.toString()) ??
        false;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
