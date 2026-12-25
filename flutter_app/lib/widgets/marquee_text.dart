import 'package:material_ui/material_ui.dart';

/// 一行字：放得下就置中，放不下就像跑馬燈一樣往左捲，捲完一圈停一下再繼續。
///
/// 系統關掉動畫時不捲，超出的部分用「…」。
class MarqueeText extends StatelessWidget {
  const MarqueeText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final still = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: style,
    );
    if (MediaQuery.disableAnimationsOf(context)) return still;
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
          maxLines: 1,
        )..layout();
        final width = painter.width;
        painter.dispose();
        if (width <= constraints.maxWidth) return still;
        return _Scrolling(text: text, style: style, textWidth: width);
      },
    );
  }
}

class _Scrolling extends StatefulWidget {
  const _Scrolling({
    required this.text,
    required this.style,
    required this.textWidth,
  });

  final String text;
  final TextStyle style;
  final double textWidth;

  @override
  State<_Scrolling> createState() => _ScrollingState();
}

class _ScrollingState extends State<_Scrolling>
    with SingleTickerProviderStateMixin {
  /// 每圈開頭停多久。
  static const _pause = 2.0;

  /// 每秒捲多少。
  static const _speed = 30.0;

  /// 句尾和下一圈句首的間隔。
  static const _gap = 40.0;

  late final AnimationController _controller = AnimationController(vsync: this);

  double get _distance => widget.textWidth + _gap;
  double get _seconds => _pause + _distance / _speed;

  void _start() => _controller
    ..duration = Duration(milliseconds: (_seconds * 1000).round())
    ..repeat();

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_Scrolling old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.textWidth != widget.textWidth) {
      _controller.value = 0;
      _start();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Text(
      widget.text,
      maxLines: 1,
      softWrap: false,
      style: widget.style,
    );
    return ClipRect(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, child) {
          final moving = _controller.value * _seconds - _pause;
          return Transform.translate(
            offset: Offset(moving <= 0 ? 0 : -moving * _speed, 0),
            child: child,
          );
        },
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          clipBehavior: Clip.none,
          child: Row(
            children: [
              text,
              const SizedBox(width: _gap),
              ExcludeSemantics(child: text),
            ],
          ),
        ),
      ),
    );
  }
}
