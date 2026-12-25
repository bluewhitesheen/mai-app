import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../data/net/cover_store.dart';
import '../providers/cover_provider.dart';

/// 曲繪。封面還沒下載、沒有圖或圖壞掉時，是同樣大小的色塊 + 首字。
/// 色塊顏色依曲名固定（[MaiColors.jacketFor]），同一首歌每次都一樣。
class Jacket extends ConsumerStatefulWidget {
  const Jacket({
    super.key,
    required this.title,
    this.imageName,
    this.size = 48,
  });

  final String title;

  /// 封面檔名（`Chart.imageName`）
  final String? imageName;

  /// 邊長（正方形）
  final double size;

  @override
  ConsumerState<Jacket> createState() => _JacketState();
}

class _JacketState extends ConsumerState<Jacket> {
  File? _file;
  CoverRequest? _request;
  StreamSubscription<String?>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(Jacket old) {
    super.didUpdateWidget(old);
    if (old.imageName != widget.imageName) _load();
  }

  @override
  void dispose() {
    _changes?.cancel();
    _request?.cancel();
    super.dispose();
  }

  void _load() {
    _changes?.cancel();
    _changes = null;
    _request?.cancel();
    _request = null;
    _file = null;
    final name = widget.imageName;
    if (name == null) return;
    final store = ref.read(coverStoreProvider);
    _file = store.cached(name);
    if (_file != null) return;
    // 背景抓到同一張，或又可以下載時（例如接上 Wi-Fi），不用等重新打開畫面。
    _changes = store.changes.listen((changed) {
      if (_file != null) return;
      if (changed == null) {
        setState(_load);
      } else if (changed == name) {
        setState(() => _file = store.cached(name));
      }
    });
    final request = _request = store.request(name);
    request.file.then((file) {
      if (mounted && file != null && identical(request, _request)) {
        setState(() => _file = file);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final block = _TitleBlock(title: widget.title, size: size);
    // 純裝飾，曲名已經在旁邊的文字裡，不給讀螢幕軟體重複念。
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: switch (_file) {
          null => block,
          final file => Image(
            key: ValueKey(file.path),
            image: ResizeImage(
              FileImage(file),
              // 用顯示的大小解碼，省記憶體。
              width: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
            ),
            fit: BoxFit.cover,
            frameBuilder: (_, image, frame, _) => frame == null
                ? block
                : ClipRRect(borderRadius: _radius, child: image),
            errorBuilder: (_, _, _) => block,
          ),
        },
      ),
    );
  }
}

const _radius = BorderRadius.all(Radius.circular(10));

class _TitleBlock extends StatelessWidget {
  const _TitleBlock({required this.title, required this.size});

  final String title;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final initial = title.characters.isEmpty ? '' : title.characters.first;
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: colors.jacketFor(title),
        borderRadius: _radius,
      ),
      child: Text(
        initial,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: colors.jacketText,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
          height: 1,
        ),
      ),
    );
  }
}
