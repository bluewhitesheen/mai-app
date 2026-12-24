import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../providers/ota_provider.dart';

/// 曲繪。封面還沒到、沒有圖、圖壞掉，或封面停用時，是同樣大小的色塊 + 首字。
/// 色塊顏色依曲名固定（[MaiColors.jacketFor]），同一首歌每次都一樣。
///
/// 沒給 [imageName] 就只有色塊，不需要 `ProviderScope`。
class Jacket extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final imageName = this.imageName;
    final block = _TitleBlock(title: title, size: size);
    // 純裝飾，曲名已經在旁邊的文字裡，不給讀螢幕軟體重複念。
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: imageName == null
            ? block
            : _Cover(imageName: imageName, size: size, fallback: block),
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

/// 封面設定有值才去要圖；設定改變時跟著換。
class _Cover extends ConsumerWidget {
  const _Cover({
    required this.imageName,
    required this.size,
    required this.fallback,
  });

  final String imageName;
  final double size;
  final Widget fallback;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final covers = ref.watch(otaCoversProvider).value;
    if (covers == null) return fallback;
    return _CoverImage(
      // 換圖或換網址就從頭來：換網址時，進行中的要求會被取消
      key: ValueKey((imageName, covers.baseUrl)),
      imageName: imageName,
      size: size,
      fallback: fallback,
    );
  }
}

class _CoverImage extends ConsumerStatefulWidget {
  const _CoverImage({
    super.key,
    required this.imageName,
    required this.size,
    required this.fallback,
  });

  final String imageName;
  final double size;
  final Widget fallback;

  @override
  ConsumerState<_CoverImage> createState() => _CoverImageState();
}

class _CoverImageState extends ConsumerState<_CoverImage> {
  File? _file;

  /// 所在的分頁、頁面是不是正在顯示（被蓋住的會停掉 ticker）
  bool _visible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    // 已經抓過的直接用，捲回來時不會閃一下色塊
    _file ??= ref.read(coverStoreProvider).storedFile(widget.imageName);
    // 上次沒拿到的，回到這個分頁時再要一次（太快重試由 CoverStore 擋）
    if (_visible && _file == null) unawaited(_load());
  }

  Future<void> _load() async {
    final file = await ref
        .read(coverStoreProvider)
        .fileOf(widget.imageName, isWanted: () => mounted && _visible);
    if (file != null && mounted) setState(() => _file = file);
  }

  @override
  Widget build(BuildContext context) {
    final file = _file;
    if (file == null) return widget.fallback;
    return Image.file(
      file,
      fit: BoxFit.cover,
      // 用顯示的大小解碼，省記憶體；比原圖大時不會放大
      cacheWidth: (widget.size * MediaQuery.devicePixelRatioOf(context)).ceil(),
      frameBuilder: (_, image, frame, _) => frame == null
          ? widget.fallback
          : ClipRRect(borderRadius: _radius, child: image),
      errorBuilder: (_, _, _) => widget.fallback,
    );
  }
}
