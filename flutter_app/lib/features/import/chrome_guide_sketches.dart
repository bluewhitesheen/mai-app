/// 教學頁的示意圖，用元件畫的，不是真的截圖。要點的地方用強調色框起來。
/// 只是輔助，旁邊的文字已經講完整了，所以報讀程式會略過。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';

/// 外框和「示意圖」三個字。
class _Sketch extends StatelessWidget {
  const _Sketch({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.bg,
          border: Border.all(color: colors.border),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Text(
              '示意圖',
              style: AppText.caption.copyWith(color: colors.textMuted),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// 一塊圓角底色；[highlight] 是要點的地方。
class _Box extends StatelessWidget {
  const _Box({required this.child, this.highlight = false});

  final Widget child;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceAlt,
        border: Border.all(
          color: highlight ? colors.accent : colors.surfaceAlt,
          width: 2,
        ),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: child,
    );
  }
}

/// 單行小字，太長就「…」。
class _Line extends StatelessWidget {
  const _Line(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppText.small.copyWith(
        color: strong ? colors.text : colors.textMuted,
      ),
    );
  }
}

/// 沒有實際文字的灰條，代表不重要的內容。
class _Bar extends StatelessWidget {
  const _Bar({required this.widthFactor});

  final double widthFactor;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: Alignment.centerLeft,
    widthFactor: widthFactor,
    child: Container(
      height: 8,
      decoration: BoxDecoration(
        color: MaiColors.of(context).border,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    ),
  );
}

/// 網址列右邊的 ⋮，打開後第一排的 ★。
class ChromeMenuSketch extends StatelessWidget {
  const ChromeMenuSketch({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return _Sketch(
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            const Expanded(child: _Box(child: _Line('maimai DX NET'))),
            _Box(
              highlight: true,
              child: Icon(Icons.more_vert, size: 20, color: colors.text),
            ),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final icon in const [
              Icons.arrow_forward,
              Icons.star_border,
              Icons.download,
              Icons.info_outline,
              Icons.refresh,
            ])
              if (icon == Icons.star_border)
                _Box(
                  highlight: true,
                  child: Icon(icon, size: 20, color: colors.text),
                )
              else
                Icon(icon, size: 20, color: colors.textMuted),
          ],
        ),
      ],
    );
  }
}

/// 「編輯書籤」：改名稱和網址，按左上角返回。
class EditBookmarkSketch extends StatelessWidget {
  const EditBookmarkSketch({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return _Sketch(
      children: [
        Row(
          spacing: AppSpacing.sm,
          children: [
            _Box(
              highlight: true,
              child: Icon(Icons.arrow_back, size: 20, color: colors.text),
            ),
            const Expanded(child: _Line('編輯書籤', strong: true)),
          ],
        ),
        const _Line('名稱'),
        _Box(child: _Line(name, strong: true)),
        const _Line('網址'),
        const _Box(child: _Line('javascript:…', strong: true)),
      ],
    );
  }
}

/// 網址列輸入書籤名稱後的建議清單，要點有星號的那一筆。
class AddressBarSketch extends StatelessWidget {
  const AddressBarSketch({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return _Sketch(
      children: [
        _Box(child: _Line(name, strong: true)),
        for (final width in const [0.6, 0.45, 0.7])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Icon(Icons.search, size: 20, color: colors.textMuted),
                Expanded(child: _Bar(widthFactor: width)),
              ],
            ),
          ),
        _Box(
          highlight: true,
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Icon(Icons.star, size: 20, color: colors.text),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Line(name, strong: true),
                    const _Line('javascript:…'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 書籤面板的「傳到 mai-app」，和分享選單裡的 mai-app。
class ShareSketch extends StatelessWidget {
  const ShareSketch({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    Widget app(String? label) => Expanded(
      child: Column(
        spacing: AppSpacing.xs,
        children: [
          _Box(
            highlight: label != null,
            child: Icon(
              label == null ? Icons.apps : Icons.music_note,
              size: 24,
              color: label == null ? colors.textMuted : colors.text,
            ),
          ),
          if (label == null)
            const SizedBox(width: 40, child: _Bar(widthFactor: 1))
          else
            _Line(label, strong: true),
        ],
      ),
    );
    return _Sketch(
      children: [
        const _Box(
          highlight: true,
          child: Center(child: _Line('傳到 mai-app', strong: true)),
        ),
        Icon(Icons.arrow_downward, size: 20, color: colors.textMuted),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [app(null), app('mai-app'), app(null)],
        ),
      ],
    );
  }
}
