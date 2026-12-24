import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/share/image_export.dart';

/// 分享圖片、存到相簿。
final imageExporterProvider = Provider<ImageExporter>(
  (ref) => MethodChannelImageExporter(),
);

/// 這台手機能不能分享、存到相簿。
final imageExportSupportProvider = FutureProvider<ImageExportSupport>(
  (ref) => ref.watch(imageExporterProvider).support(),
);
