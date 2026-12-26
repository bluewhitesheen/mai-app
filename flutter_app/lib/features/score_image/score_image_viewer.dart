import 'package:material_ui/material_ui.dart';

/// 全螢幕看圖：雙指縮放、點兩下放大或還原、沒放大時左右滑換張。
class ScoreImageViewer extends StatefulWidget {
  const ScoreImageViewer({
    super.key,
    required this.images,
    this.initialIndex = 0,
  });

  final List<ImageProvider> images;
  final int initialIndex;

  @override
  State<ScoreImageViewer> createState() => _ScoreImageViewerState();
}

/// 點兩下放大的倍率。
const _doubleTapScale = 3.0;

class _ScoreImageViewerState extends State<ScoreImageViewer> {
  late final _pages = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;
  final _transform = TransformationController();
  Offset _doubleTapAt = Offset.zero;
  bool _zoomed = false;

  /// 按在螢幕上的手指數。兩指時不能換頁，不然縮放會被換頁的手勢搶走。
  int _pointers = 0;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransform);
  }

  @override
  void dispose() {
    _transform.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _onTransform() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
  }

  void _setPointers(int value) {
    final wasMulti = _pointers > 1;
    _pointers = value < 0 ? 0 : value;
    if (wasMulti != _pointers > 1) setState(() {});
  }

  void _onDoubleTap() {
    if (_zoomed) {
      _transform.value = Matrix4.identity();
      return;
    }
    // 點的位置放大後留在原地。
    final offset = _doubleTapAt * (1 - _doubleTapScale);
    _transform.value = Matrix4.identity()
      ..translateByDouble(offset.dx, offset.dy, 0, 1)
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      title: widget.images.length > 1
          ? Text('${_index + 1}/${widget.images.length}')
          : null,
    ),
    body: SafeArea(
      top: false,
      child: Listener(
        onPointerDown: (_) => _setPointers(_pointers + 1),
        onPointerUp: (_) => _setPointers(_pointers - 1),
        onPointerCancel: (_) => _setPointers(_pointers - 1),
        child: PageView.builder(
          controller: _pages,
          physics: _zoomed || _pointers > 1
              ? const NeverScrollableScrollPhysics()
              : null,
          onPageChanged: (value) => setState(() {
            _index = value;
            _transform.value = Matrix4.identity();
          }),
          itemCount: widget.images.length,
          itemBuilder: (context, i) => GestureDetector(
            onDoubleTapDown: (details) => _doubleTapAt = details.localPosition,
            onDoubleTap: _onDoubleTap,
            child: InteractiveViewer(
              transformationController: i == _index ? _transform : null,
              panEnabled: _zoomed,
              maxScale: 8,
              child: SizedBox.expand(
                child: Image(
                  image: widget.images[i],
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: '成績圖第 ${i + 1} 張',
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
