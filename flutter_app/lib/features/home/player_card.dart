import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/net/player_images.dart';
import '../../domain/completion.dart';
import '../../domain/dates.dart';
import '../../domain/player.dart';
import '../../domain/rating.dart';
import '../../widgets/rating_plate.dart';
import '../../widgets/widgets.dart';

/// 從最佳成績算出來的數字（呼叫端用 domain 函式算好）。
class PlayerStats {
  const PlayerStats({required this.b50, required this.ap, required this.sss});

  final B50 b50;
  final Completion ap;
  final Completion sss;
}

/// 首頁的玩家卡：大頭貼、名稱、區域、段位、稱號、DX Rating（新曲／舊曲）、
/// AP 以上與 SSS 以上兩個統計、上次同步時間與「立即同步」。
///
/// 玩家資料和成績是分開抓的，可能只有其中一個：
/// - 沒有 [player]：名稱的位置顯示「還沒抓玩家資料」。
/// - 沒有 [stats]：Rating 改顯示官方頁面的數字（標「官方」），不顯示統計。
/// - [images] 缺哪張就用沒有圖的樣子：大頭貼是名稱首字，Rating 是大數字，段位不顯示。
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.region,
    required this.player,
    required this.stats,
    this.images = PlayerImages.none,
    required this.lastSync,
    required this.now,
    required this.onSync,
  });

  /// 這張卡是哪一區的帳號。
  final NetRegion region;
  final Player? player;
  final PlayerStats? stats;

  /// 同步時存下來的官方圖片。
  final PlayerImages images;

  /// 上次同步成績的時間；沒同步過是 null。
  final DateTime? lastSync;

  /// 算「上次同步　今天 13:29」用的現在時間。
  final DateTime now;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final small = AppText.small.copyWith(color: colors.textMuted);
    final player = this.player;
    final stats = this.stats;
    final lastSync = this.lastSync;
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
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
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
                          height: 28,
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
                rating: stats?.b50.total ?? player?.officialRating,
                official: stats == null,
                plate: images.ratingBase,
              ),
            ),
            if (stats != null)
              Text(
                '新曲 ${stats.b50.newTotal}\n舊曲 ${stats.b50.oldTotal}',
                textAlign: TextAlign.right,
                style: AppText.small
                    .merge(AppText.number)
                    .copyWith(height: 20 / 13, color: colors.textSecondary),
              ),
          ],
        ),
        if (stats != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Expanded(
                child: _Stat(label: 'AP 以上', value: stats.ap),
              ),
              Expanded(
                child: _Stat(label: 'SSS 以上 · MAS', value: stats.sss),
              ),
            ],
          ),
        Row(
          children: [
            Expanded(
              child: Text(
                lastSync == null
                    ? '還沒同步成績'
                    : '上次同步　${relativeDayLabel(lastSync, now: now)} '
                          '${hhmm(lastSync)}',
                style: small.merge(AppText.number),
              ),
            ),
            // 文字對齊卡片內緣（按鈕自己有左右 8 的內距）。
            Transform.translate(
              offset: const Offset(AppSpacing.sm, 0),
              child: TextButton(
                onPressed: onSync,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accent,
                  textStyle: AppText.small.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  minimumSize: const Size(44, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('立即同步'),
              ),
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
            fontSize: 44,
            fontWeight: FontWeight.w800,
            height: 50 / 44,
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
            width: 206,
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
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.avatar,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: colors.accent,
        ),
      ),
    );
    return ExcludeSemantics(
      child: switch (icon) {
        null => placeholder,
        final icon => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            icon,
            width: 64,
            height: 64,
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

/// 「AP 以上 70 / 120」加一條進度條。
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final Completion value;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Text(
              label,
              style: AppText.small.copyWith(color: colors.textSecondary),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${value.value} ',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                  TextSpan(
                    text: '/ ${value.total}',
                    style: AppText.small.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
              style: AppText.number,
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                child: ColoredBox(
                  color: colors.border,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: value.ratio,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
