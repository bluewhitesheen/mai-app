import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/play_detail.dart';
import 'database_provider.dart';

/// 一次遊玩（`plays.id`）的判定數；沒抓到過是 null。同步抓完會重讀。
final playDetailProvider = FutureProvider.family<PlayDetail?, int>((
  ref,
  id,
) async {
  return ref.watch(appDatabaseProvider).recordsDao.playDetail(id);
});
