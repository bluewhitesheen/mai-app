import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/net/cover_store.dart';

/// 歌曲封面的下載與快取（測試換成假的）。
final coverStoreProvider = Provider<CoverStore>((ref) => FileCoverStore());
