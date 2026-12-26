/// 陽春版 theme：只有一套深色，不做自訂配色。
/// 從 Expo 原型的 `app/src/theme/index.ts` 移植。要改色就改這裡，元件一律從這裡拿值。
///
/// 用法：
/// - Material 元件的顏色走 `Theme.of(context).colorScheme`。
/// - 其他自訂色（DX/STD、難度、熱力圖…）用 `MaiColors.of(context)`。
/// - 間距、圓角、字級用 [AppSpacing]、[AppRadius]、[AppText]。
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/rating.dart';
import '../domain/song_list.dart';

/// 原型 `colors` 的原始色值，只在這個檔案內用。
abstract final class _P {
  static const bg = Color(0xFF1F1E33);
  static const surface = Color(0xFF2B2A4A);
  static const surfaceAlt = Color(0xFF35345C);
  static const border = Color(0xFF4A4980);
  static const controlBorder = Color(0xFF7473B4);
  static const tabBar = Color(0xFF25243F);
  static const text = Color(0xFFECEEFE);
  static const textSecondary = Color(0xFFB9BCE6);
  static const textMuted = Color(0xFF9FA3D8);
  static const accent = Color(0xFFFF7AB8);
  static const positive = Color(0xFF8FF0B8);
  static const positiveBg = Color(0xFF1D4A3A);
  static const negative = Color(0xFFFF9B9B);
  static const segmentSelected = Color(0xFF42407F);
  static const dx = Color(0xFFF5A04A);
  static const std = Color(0xFF6AA8FF);
  static const onBadge = Color(0xFF1A1033);
  static const basic = Color(0xFF4FD27B);
  static const advanced = Color(0xFFF8C44A);
  static const expert = Color(0xFFFF7B8F);
  static const master = Color(0xFFB58CFF);
  static const remaster = Color(0xFFE3C8FF);
  static const utage = Color(0xFF58DCEB);
  static const jacketText = Color(0xD0FFFFFF);
  static const avatar = Color(0xFF45438A);
}

/// 原型 theme 的所有色彩 token，掛在 [ThemeData.extensions] 上。
@immutable
class MaiColors extends ThemeExtension<MaiColors> {
  const MaiColors({
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.controlBorder,
    required this.tabBar,
    required this.text,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.positive,
    required this.positiveBg,
    required this.negative,
    required this.segmentSelected,
    required this.dx,
    required this.std,
    required this.onBadge,
    required this.basic,
    required this.advanced,
    required this.expert,
    required this.master,
    required this.remaster,
    required this.utage,
    required this.heat,
    required this.jacket,
    required this.jacketText,
    required this.avatar,
    required this.rankBuckets,
  });

  /// 唯一的一套深色。
  static const MaiColors dark = MaiColors(
    bg: _P.bg,
    surface: _P.surface,
    surfaceAlt: _P.surfaceAlt,
    border: _P.border,
    controlBorder: _P.controlBorder,
    tabBar: _P.tabBar,
    text: _P.text,
    textSecondary: _P.textSecondary,
    textMuted: _P.textMuted,
    accent: _P.accent,
    positive: _P.positive,
    positiveBg: _P.positiveBg,
    negative: _P.negative,
    // 原型寫死在 Segmented 裡的選中底色，收進 token。
    segmentSelected: _P.segmentSelected,
    dx: _P.dx,
    std: _P.std,
    onBadge: _P.onBadge,
    basic: _P.basic,
    advanced: _P.advanced,
    expert: _P.expert,
    master: _P.master,
    remaster: _P.remaster,
    utage: _P.utage,
    heat: [
      Color(0xFF36355E),
      Color(0xFF1F6B45),
      Color(0xFF23934F),
      Color(0xFF2FBF63),
      Color(0xFF5EE58C),
    ],
    // 原型 ChartRow.tsx 的 jacketColors：曲繪佔位色塊，依曲名挑一個。
    jacket: [
      Color(0xFF4B6FD6),
      Color(0xFF6A4A8F),
      Color(0xFFD0638F),
      Color(0xFF2F8F7A),
      Color(0xFF8A5A2B),
      Color(0xFF5A5FC9),
      Color(0xFFB0456A),
      Color(0xFF3C7FA8),
    ],
    jacketText: _P.jacketText,
    // 原型首頁寫死的頭像底色。
    avatar: _P.avatar,
    // 原型歌曲頁的 BUCKET_COLORS，順序同 [RankBucket]。
    rankBuckets: [
      Color(0xFFFF7AB8),
      Color(0xFFE2629F),
      Color(0xFFB58CFF),
      Color(0xFF8F74E0),
      Color(0xFF6A8CF0),
      Color(0xFF4F6DC4),
      Color(0xFF6B6F9E),
      Color(0xFF55547F),
    ],
  );

  /// 從目前的 theme 取出 [MaiColors]。theme 沒掛就退回 [dark]。
  static MaiColors of(BuildContext context) =>
      Theme.of(context).extension<MaiColors>() ?? dark;

  // 底色與文字
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;

  /// 搜尋框、選單按鈕的框線，比 [border] 亮：對底色和卡片色都有 3:1（WCAG 1.4.11）。
  final Color controlBorder;
  final Color tabBar;
  final Color text;
  final Color textSecondary;
  final Color textMuted;

  // 強調與正負
  final Color accent;
  final Color positive;
  final Color positiveBg;
  final Color negative;
  final Color segmentSelected;

  // 譜面類型；徽章上的字用 [onBadge]
  final Color dx;
  final Color std;
  final Color onBadge;

  // 難度
  final Color basic;
  final Color advanced;
  final Color expert;
  final Color master;
  final Color remaster;
  final Color utage;

  /// 熱力圖 0..4 級，固定 5 個顏色。
  final List<Color> heat;

  /// 曲繪佔位色塊的候選色（固定 8 個），用 [jacketFor] 依曲名挑。
  final List<Color> jacket;

  /// 曲繪佔位色塊上首字的顏色。
  final Color jacketText;

  /// 首頁玩家頭像（名稱首字）的底色。
  final Color avatar;

  /// 歌曲頁評價分布條各組的顏色，長度和 [RankBucket.values] 相同，用 [rankBucket] 取。
  final List<Color> rankBuckets;

  /// 評價分布組 [bucket] 的顏色。
  Color rankBucket(RankBucket bucket) => rankBuckets[bucket.index];

  /// DX/STD 徽章的底色。
  Color chartType(ChartType type) => switch (type) {
    ChartType.dx => dx,
    ChartType.std => std,
    ChartType.utage => utage,
  };

  /// 難度的顏色。
  Color difficulty(Difficulty d) => switch (d) {
    Difficulty.basic => basic,
    Difficulty.advanced => advanced,
    Difficulty.expert => expert,
    Difficulty.master => master,
    Difficulty.reMaster => remaster,
    Difficulty.utage => utage,
  };

  /// 熱力圖第 [level] 級的顏色；超出範圍會夾到 0..4。
  Color heatLevel(int level) => heat[level.clamp(0, heat.length - 1)];

  /// 曲繪佔位色：曲名各字碼位相加，對 [jacket] 取餘數（和原型一樣）。
  Color jacketFor(String title) {
    final code = title.runes.fold(0, (s, r) => s + r);
    return jacket[code % jacket.length];
  }

  @override
  MaiColors copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? border,
    Color? controlBorder,
    Color? tabBar,
    Color? text,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? positive,
    Color? positiveBg,
    Color? negative,
    Color? segmentSelected,
    Color? dx,
    Color? std,
    Color? onBadge,
    Color? basic,
    Color? advanced,
    Color? expert,
    Color? master,
    Color? remaster,
    Color? utage,
    List<Color>? heat,
    List<Color>? jacket,
    Color? jacketText,
    Color? avatar,
    List<Color>? rankBuckets,
  }) {
    return MaiColors(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      border: border ?? this.border,
      controlBorder: controlBorder ?? this.controlBorder,
      tabBar: tabBar ?? this.tabBar,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      positive: positive ?? this.positive,
      positiveBg: positiveBg ?? this.positiveBg,
      negative: negative ?? this.negative,
      segmentSelected: segmentSelected ?? this.segmentSelected,
      dx: dx ?? this.dx,
      std: std ?? this.std,
      onBadge: onBadge ?? this.onBadge,
      basic: basic ?? this.basic,
      advanced: advanced ?? this.advanced,
      expert: expert ?? this.expert,
      master: master ?? this.master,
      remaster: remaster ?? this.remaster,
      utage: utage ?? this.utage,
      heat: heat ?? this.heat,
      jacket: jacket ?? this.jacket,
      jacketText: jacketText ?? this.jacketText,
      avatar: avatar ?? this.avatar,
      rankBuckets: rankBuckets ?? this.rankBuckets,
    );
  }

  @override
  MaiColors lerp(MaiColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return MaiColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surfaceAlt: l(surfaceAlt, other.surfaceAlt),
      border: l(border, other.border),
      controlBorder: l(controlBorder, other.controlBorder),
      tabBar: l(tabBar, other.tabBar),
      text: l(text, other.text),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      accent: l(accent, other.accent),
      positive: l(positive, other.positive),
      positiveBg: l(positiveBg, other.positiveBg),
      negative: l(negative, other.negative),
      segmentSelected: l(segmentSelected, other.segmentSelected),
      dx: l(dx, other.dx),
      std: l(std, other.std),
      onBadge: l(onBadge, other.onBadge),
      basic: l(basic, other.basic),
      advanced: l(advanced, other.advanced),
      expert: l(expert, other.expert),
      master: l(master, other.master),
      remaster: l(remaster, other.remaster),
      utage: l(utage, other.utage),
      heat: other.heat.length == heat.length
          ? [for (var i = 0; i < heat.length; i++) l(heat[i], other.heat[i])]
          : (t < 0.5 ? heat : other.heat),
      jacket: other.jacket.length == jacket.length
          ? [
              for (var i = 0; i < jacket.length; i++)
                l(jacket[i], other.jacket[i]),
            ]
          : (t < 0.5 ? jacket : other.jacket),
      jacketText: l(jacketText, other.jacketText),
      avatar: l(avatar, other.avatar),
      rankBuckets: other.rankBuckets.length == rankBuckets.length
          ? [
              for (var i = 0; i < rankBuckets.length; i++)
                l(rankBuckets[i], other.rankBuckets[i]),
            ]
          : (t < 0.5 ? rankBuckets : other.rankBuckets),
    );
  }
}

/// App 唯一支援的語系：繁體中文（台灣）。
const Locale maiLocale = Locale.fromSubtags(
  languageCode: 'zh',
  scriptCode: 'Hant',
  countryCode: 'TW',
);

/// 間距（原型的 `spacing`）。
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 14;
  static const double xxl = 18;
}

/// 圓角（原型的 `radius`）。
abstract final class AppRadius {
  static const double sm = 6;
  static const double md = 12;
  static const double lg = 16;
  static const double pill = 999;
}

/// 字級（原型的 `font`）。不含顏色，顏色由 theme 或呼叫端決定。
abstract final class AppText {
  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle heading = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );
  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle small = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
  static const TextStyle caption = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.2,
  );

  /// 單曲頁成績格子的數字，方角、像機台計分板。只有英數，中文會退回系統字體。
  static const TextStyle stat = TextStyle(
    fontFamily: 'Oxanium',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation.weight(600)],
  );

  /// 數字等寬，疊在其他字級上用：`AppText.body.merge(AppText.number)`。
  static const TextStyle number = TextStyle(
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// 對應原型色彩的深色 [ColorScheme]。
const ColorScheme maiColorScheme = ColorScheme(
  brightness: Brightness.dark,
  primary: _P.accent,
  onPrimary: _P.onBadge,
  primaryContainer: _P.surfaceAlt,
  onPrimaryContainer: _P.accent,
  secondary: _P.accent,
  onSecondary: _P.onBadge,
  // NavigationBar 的選中指示器、SegmentedButton 的選中底色用這個
  secondaryContainer: _P.segmentSelected,
  onSecondaryContainer: _P.text,
  tertiary: _P.positive,
  onTertiary: _P.onBadge,
  tertiaryContainer: _P.positiveBg,
  onTertiaryContainer: _P.positive,
  error: _P.negative,
  onError: _P.onBadge,
  surface: _P.bg,
  onSurface: _P.text,
  onSurfaceVariant: _P.textSecondary,
  surfaceDim: _P.bg,
  surfaceBright: _P.surfaceAlt,
  surfaceContainerLowest: _P.bg,
  surfaceContainerLow: _P.tabBar,
  surfaceContainer: _P.surface,
  surfaceContainerHigh: _P.surfaceAlt,
  surfaceContainerHighest: _P.surfaceAlt,
  outline: _P.border,
  outlineVariant: _P.border,
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: _P.text,
  onInverseSurface: _P.bg,
  inversePrimary: Color(0xFFB0306E),
  // 不要 M3 的高度染色，維持原型的平面色塊
  surfaceTint: Color(0x00000000),
);

/// 系統列（頂端狀態列、Android 底部導覽列）的樣式，由 `MaiApp` 用
/// `AnnotatedRegion` 套在整個 app 上。
///
/// App 是 edge-to-edge（targetSdk 36 在 Android 15+ 強制；`main()` 也替舊版開了），
/// 系統列是透明的，底下露出來的就是 app 自己畫的東西：分頁頁面是 tab bar 的底色
/// （[NavigationBar] 的 Material 會延伸到導覽列後面），其他頁面是 Scaffold 底色。
/// - 導覽列：透明＋淺色圖示，並關掉三鍵導覽在 Android 10+ 預設加的半透明遮罩
///   （contrast enforced），不然 tab bar 上會蓋一層淺灰。
///   Android 15+ 的 `setNavigationBarColor` 已經無效，透明色只對舊版有用。
/// - 狀態列：透明＋淺色圖示，和 [AppBar] 在深色底下的預設一致。
const SystemUiOverlayStyle maiSystemUiOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Color(0x00000000),
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Color(0x00000000),
  systemNavigationBarDividerColor: Color(0x00000000),
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarContrastEnforced: false,
);

/// App 唯一的 theme（深色）。
ThemeData buildMaiTheme() {
  const c = MaiColors.dark;
  const scheme = maiColorScheme;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    dividerColor: c.border,
    extensions: const [MaiColors.dark],
    textTheme: TextTheme(
      headlineSmall: AppText.title,
      titleMedium: AppText.heading,
      bodyLarge: AppText.body,
      bodyMedium: AppText.body,
      bodySmall: AppText.small.copyWith(color: c.textSecondary),
      labelSmall: AppText.caption,
    ),
    appBarTheme: AppBarThemeData(
      backgroundColor: c.tabBar,
      foregroundColor: c.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: AppText.heading.copyWith(color: c.text),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.tabBar,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      indicatorColor: c.segmentSelected,
      // M3 預設 80，比原型（React Navigation 預設約 49～56）高很多。
      // 保留指示器與 1.3 倍字級標籤需要的高度。
      height: 58,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? c.accent
              : c.textSecondary,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: states.contains(WidgetState.selected)
              ? c.accent
              : c.textSecondary,
        ),
      ),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: c.border),
      ),
    ),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
  );
}
