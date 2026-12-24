import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart';
import '../../data/net/net_regions.dart';
import '../../domain/rating.dart';

/// 點 [chart] 時開它在 [region] 的單曲頁；對不到歌曲資料的是 null（不能點）。
VoidCallback? openSongCallback(
  BuildContext context, {
  required NetRegion? region,
  required Chart? chart,
}) {
  final songId = chart?.songId;
  if (region == null || chart == null || songId == null) return null;
  return () => context.push(
    AppRoutes.songFor(
      region: region,
      songId: songId,
      type: chart.type,
      difficulty: chart.difficulty,
    ),
  );
}
