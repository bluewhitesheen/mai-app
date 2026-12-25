import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/arcades/arcade.dart';
import '../data/arcades/bundled_arcades.dart';

/// 開啟附近機廳頁時才載入。
final arcadesProvider = FutureProvider.autoDispose<ArcadeCatalog>(
  (ref) => loadBundledArcades(),
);
