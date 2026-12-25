import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/player_images.dart';
import '../../domain/player.dart';
import '../../domain/rating.dart';
import '../../widgets/rating_plate.dart';
import '../../widgets/widgets.dart';

/// 首頁的玩家卡；沒有成績時顯示官方 Rating。
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.region,
    required this.player,
    required this.b50,
    this.images = PlayerImages.none,
  });

  /// 這張卡是哪一區的帳號。
  final NetRegion region;
  final Player? player;
  final B50? b50;

  /// 同步時存下來的官方圖片。
  final PlayerImages images;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final player = this.player;
    final b50 = this.b50;
    return AppCard(
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            _Avatar(name: player?.name ?? '', icon: images.icon),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  Text(
                    player?.name ?? '還沒抓玩家資料',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.title.copyWith(
                      fontSize: 18,
                      letterSpacing: 1,
                      color: colors.text,
                    ),
                  ),
                  // 稱號太長就換到下一行。
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Pill(label: region.label),
                      if (images.courseRank case final image?)
                        Image.memory(
                          image,
                          height: 24,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                          semanticLabel: '段位',
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      if (player?.title case final title?) Pill(label: title),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _Rating(
                rating: b50?.total ?? player?.officialRating,
                official: b50 == null,
                plate: images.ratingBase,
              ),
            ),
            if (b50 != null)
              Text(
                '新曲 ${b50.newTotal}\n舊曲 ${b50.oldTotal}',
                textAlign: TextAlign.right,
                style: AppText.small
                    .merge(AppText.number)
                    .copyWith(height: 1.5, color: colors.textSecondary),
              ),
          ],
        ),
      ],
    );
  }
}

/// DX Rating：有官方的框就把數字放進框裡，沒有就是大數字。
class _Rating extends StatelessWidget {
  const _Rating({
    required this.rating,
    required this.official,
    required this.plate,
  });

  final int? rating;

  /// 這是官方頁面的數字，不是用成績算的。
  final bool official;
  final Uint8List? plate;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final rating = this.rating;
    final plate = this.plate;
    final caption = Text(
      official ? 'DX RATING（官方）' : 'DX RATING',
      style: AppText.caption.copyWith(color: colors.textMuted),
    );
    final number = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        caption,
        Text(
          '${rating ?? '-'}',
          style: AppText.number.copyWith(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 40 / 34,
            color: colors.text,
          ),
        ),
      ],
    );
    if (rating == null || plate == null) return number;
    // 旁邊的字變大時，框縮小到放得下。
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.xs,
        children: [
          // 框上已經有「RATING」。
          if (official) caption,
          RatingPlate(
            image: plate,
            rating: rating,
            width: 176,
            fallback: number,
          ),
        ],
      ),
    );
  }
}

/// 方形的大頭貼；沒有圖就用名稱首字。
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.icon});

  final String name;
  final Uint8List? icon;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final initial = name.isEmpty ? '?' : String.fromCharCode(name.runes.first);
    final placeholder = Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.avatar,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Text(initial, style: AppText.title.copyWith(color: colors.accent)),
    );
    return ExcludeSemantics(
      child: switch (icon) {
        null => placeholder,
        final icon => ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Image.memory(
            icon,
            width: 52,
            height: 52,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => placeholder,
          ),
        ),
      },
    );
  }
}
