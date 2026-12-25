import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/player_images.dart';
import '../../domain/player.dart';
import '../../domain/rating.dart';
import '../../widgets/rating_plate.dart';
import '../../widgets/widgets.dart';

/// 首頁的玩家卡，照機台上方螢幕的排法：Frame 當背景，名牌疊在左上。
/// 沒有成績時顯示官方 Rating。
class PlayerCard extends StatelessWidget {
  const PlayerCard({
    super.key,
    required this.player,
    required this.b50,
    this.images = PlayerImages.none,
  });

  final Player? player;
  final B50? b50;

  /// 同步時存下來的官方圖片。
  final PlayerImages images;

  /// 官方 Frame 圖片的長寬比（396×165）。
  static const _frameAspect = 396 / 165;

  @override
  Widget build(BuildContext context) {
    final nameplate = Padding(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: _Nameplate(
          player: player,
          rating: b50?.total ?? player?.officialRating,
          images: images,
        ),
      ),
    );
    return AppCard(
      padding: EdgeInsets.zero,
      spacing: 0,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg - 1),
          child: switch (images.frame) {
            null => nameplate,
            final frame => Image.memory(
              frame,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => nameplate,
              frameBuilder: (_, child, _, _) => AspectRatio(
                aspectRatio: _frameAspect,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    child,
                    Align(alignment: Alignment.topCenter, child: nameplate),
                  ],
                ),
              ),
            ),
          },
        ),
      ],
    );
  }
}

/// 名牌：左邊大頭貼，右邊由上到下是 Rating 框和階級、名稱和段位、稱號。
///
/// 照固定的大小排好，再整塊縮放成卡片的寬度，所以裡面的字不跟系統字級變大。
class _Nameplate extends StatelessWidget {
  const _Nameplate({
    required this.player,
    required this.rating,
    required this.images,
  });

  final Player? player;
  final int? rating;
  final PlayerImages images;

  /// 官方名牌圖是 396×63。這裡比例高很多，字才看得清楚；圖靠右對齊，切掉的是會被
  /// 大頭貼蓋住的左邊。
  static const _size = Size(330, 78);
  static const _padding = 6.0;

  static const _panel = Color(0xF2FFFFFF);
  static const _ink = Color(0xFF26242E);

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final name = player?.name;
    return FittedBox(
      fit: BoxFit.fitWidth,
      child: MediaQuery.withNoTextScaling(
        child: Container(
          width: _size.width,
          height: _size.height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surfaceAlt,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (images.nameplate case final image?)
                _image(
                  image,
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                ),
              Padding(
                padding: const EdgeInsets.all(_padding),
                child: Row(
                  spacing: _padding,
                  children: [
                    _Avatar(name: name ?? '', icon: images.icon),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          spacing: AppSpacing.xs,
                          children: [
                            _Rating(rating: rating, plate: images.ratingBase),
                            if (images.classRank case final image?)
                              _image(image, height: 23, label: '階級'),
                          ],
                        ),
                        Container(
                          width: _TitleBar.width,
                          height: 21,
                          padding: const EdgeInsets.only(left: 6, right: 1),
                          decoration: BoxDecoration(
                            color: _panel,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            spacing: AppSpacing.xs,
                            children: [
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    name ?? '還沒抓玩家資料',
                                    maxLines: 1,
                                    style: AppText.heading.copyWith(
                                      height: 1.2,
                                      color: _ink,
                                    ),
                                  ),
                                ),
                              ),
                              if (images.courseRank case final image?)
                                _image(image, height: 20, label: '段位'),
                            ],
                          ),
                        ),
                        if (player?.title case final title?)
                          _TitleBar(title: title, base: images.titleBase),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 官方圖片；壞掉就不顯示。
Widget _image(
  Uint8List bytes, {
  double? height,
  BoxFit? fit,
  Alignment alignment = Alignment.center,
  String? label,
}) => Image.memory(
  bytes,
  height: height,
  fit: fit,
  alignment: alignment,
  gaplessPlayback: true,
  filterQuality: FilterQuality.medium,
  semanticLabel: label,
  excludeFromSemantics: label == null,
  errorBuilder: (_, _, _) => const SizedBox.shrink(),
);

/// 稱號條：官方的底條，顏色照稀有度（白、銅、銀、金、彩虹）。
class _TitleBar extends StatelessWidget {
  const _TitleBar({required this.title, required this.base});

  final String title;
  final Uint8List? base;

  /// 官方底條是 268×25。
  static const width = 193.0;
  static const _height = width * 25 / 268;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: _height,
      decoration: BoxDecoration(
        color: base == null ? _Nameplate._panel : null,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (base case final base?) _image(base, fit: BoxFit.fill),
          Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 1),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.small.copyWith(
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: _Nameplate._ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// DX Rating：有官方的框就把數字放進框裡，沒有就是文字。
class _Rating extends StatelessWidget {
  const _Rating({required this.rating, required this.plate});

  final int? rating;
  final Uint8List? plate;

  @override
  Widget build(BuildContext context) {
    final rating = this.rating;
    final number = Container(
      height: 23,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: _Nameplate._panel,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: [
          Text(
            'RATING',
            style: AppText.caption.copyWith(color: _Nameplate._ink),
          ),
          Text(
            '${rating ?? '-'}',
            style: AppText.heading
                .merge(AppText.number)
                .copyWith(height: 1.2, color: _Nameplate._ink),
          ),
        ],
      ),
    );
    final plate = this.plate;
    if (rating == null || plate == null) return number;
    return RatingPlate(
      image: plate,
      rating: rating,
      width: 23 * RatingPlateLayout.size.aspectRatio,
      fallback: number,
    );
  }
}

/// 方形的大頭貼；沒有圖就用名稱首字。
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, required this.icon});

  final String name;
  final Uint8List? icon;

  static const _side = 66.0;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final initial = name.isEmpty ? '?' : String.fromCharCode(name.runes.first);
    final placeholder = Container(
      width: _side,
      height: _side,
      alignment: Alignment.center,
      color: colors.avatar,
      child: Text(initial, style: AppText.title.copyWith(color: colors.accent)),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: switch (icon) {
          null => placeholder,
          final icon => Image.memory(
            icon,
            width: _side,
            height: _side,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => placeholder,
          ),
        },
      ),
    );
  }
}
