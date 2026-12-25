import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/net_collection.dart';
import '../data/net/net_player_parser.dart';
import '../data/net/net_regions.dart';
import '../data/net/player_images.dart';

/// 官方圖片的下載與儲存（測試換成假的）。
final playerImageStoreProvider = Provider<PlayerImageStore>(
  (ref) => FilePlayerImageStore(),
);

/// 某一區存在本機的官方圖片。
final playerImagesProvider = FutureProvider.family<PlayerImages, NetRegion>(
  (ref, region) => ref.watch(playerImageStoreProvider).load(region),
  retry: (_, _) => null,
);

/// 存好玩家資料之後呼叫：更新圖片，再讓畫面重讀。不丟例外。
///
/// 收 [container] 而不是 ref，因為下載期間呼叫的 provider 可能已經重建。
Future<void> updatePlayerImages(
  ProviderContainer container,
  NetRegion region,
  NetPlayer player,
) async {
  final store = container.read(playerImageStoreProvider);
  await store.update(region, player);
  _reload(container, region);
}

/// 同 [updatePlayerImages]，更新名牌或 Frame。
Future<void> updateCollectionImage(
  ProviderContainer container,
  NetRegion region,
  NetCollectionKind kind,
  String src,
) async {
  final store = container.read(playerImageStoreProvider);
  await store.updateCollection(region, kind, src);
  _reload(container, region);
}

void _reload(ProviderContainer container, NetRegion region) {
  try {
    container.invalidate(playerImagesProvider(region));
  } on StateError {
    // app 已經關掉了。
  }
}
