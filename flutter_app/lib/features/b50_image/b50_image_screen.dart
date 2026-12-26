import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/share/image_export.dart';
import '../../domain/rating.dart';
import '../../providers/cover_provider.dart';
import '../../providers/image_export_provider.dart';
import '../../providers/network_provider.dart';
import '../../providers/player_images_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'b50_painter.dart';
import 'b50_renderer.dart';

/// B50 圖片的預覽頁（`/b50-image`），從 Rating 頁打開：看圖、選擇要不要顯示名稱、
/// 分享、存到相簿。
///
/// 成績只在打開時讀一次，之後切換區域或同步完成都不會改變這張圖。
class B50ImageScreen extends ConsumerStatefulWidget {
  const B50ImageScreen({super.key, this.now});

  /// 產生日期；null 就用 [DateTime.now]。測試用。
  final DateTime? now;

  @override
  ConsumerState<B50ImageScreen> createState() => _B50ImageScreenState();
}

class _B50ImageScreenState extends ConsumerState<B50ImageScreen> {
  late final DateTime _createdAt = widget.now ?? DateTime.now();

  /// 打開時的成績；null 是沒有（正常從 Rating 頁進來不會這樣）
  late final UserData? _user;
  late final B50 _b50;

  bool _showName = true;
  bool _loadingStarted = false;

  /// 解碼好的封面；null 是還在等。
  Map<String, ui.Image>? _covers;

  /// 解碼好的大頭貼、段位、Rating 框；沒有的是 null。
  ui.Image? _icon;
  ui.Image? _courseRank;
  ui.Image? _ratingBase;

  /// 正在準備第幾張封面（第一次要下載，比較久）。
  String _coverProgress = '…';

  /// 沒拿到、改用色塊的封面數。
  int _missingCovers = 0;

  /// 沒拿到是因為正在用行動數據，而設定只准用 Wi-Fi。
  bool _wifiOnly = false;

  /// 目前的圖。重畫時先留著舊的墊在後面，[_rendering] 期間不能拿去分享。
  MemoryImage? _image;
  bool _rendering = true;
  bool _renderFailed = false;

  /// 第幾次產生，只有最後一次的結果算數
  int _job = 0;

  bool _exporting = false;
  bool _saved = false;
  String? _exportError;

  @override
  void initState() {
    super.initState();
    final user = ref.read(userDataProvider).value;
    _b50 = computeB50(user?.bestRecords ?? const []);
    _user = _b50.old.isEmpty && _b50.fresh.isEmpty ? null : user;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_user == null || _loadingStarted) return;
    _loadingStarted = true;
    _start();
  }

  @override
  void dispose() {
    for (final image in _covers?.values ?? const <ui.Image>[]) {
      image.dispose();
    }
    _icon?.dispose();
    _courseRank?.dispose();
    _ratingBase?.dispose();
    // 大圖離開預覽後不用留在快取裡。
    _image?.evict();
    super.dispose();
  }

  B50ImageData _dataOf(UserData user) => B50ImageData(
    playerName: _showName ? user.player?.name : null,
    regionLabel: user.region.label,
    b50: _b50,
    createdAt: _createdAt,
    // 大頭貼也認得出是誰，跟名稱一起隱藏。
    icon: _showName ? _icon : null,
    courseRank: _courseRank,
    ratingBase: _ratingBase,
  );

  Future<void> _start() async {
    final names = _dataOf(_user!).imageNames;
    final saved = ref.read(playerImagesProvider(_user.region).future);
    final covers = await loadB50Covers(
      names,
      ref.read(coverStoreProvider),
      onProgress: (i) {
        if (!mounted) return;
        setState(() => _coverProgress = '${i + 1}／${names.length}');
      },
      isCancelled: () => !mounted,
    );
    final wifiOnly =
        covers.length < names.length &&
        mounted &&
        await ref.read(networkKindProvider)() == NetworkKind.mobile &&
        mounted &&
        !await ref.read(mobileCoversProvider.future);
    final images = await saved;
    final icon = await decodePlayerImage(images.icon);
    final courseRank = await decodePlayerImage(images.courseRank);
    final ratingBase = await decodePlayerImage(images.ratingBase);
    if (!mounted) {
      for (final image in [...covers.values, icon, courseRank, ratingBase]) {
        image?.dispose();
      }
      return;
    }
    _covers = covers;
    _icon = icon;
    _courseRank = courseRank;
    _ratingBase = ratingBase;
    _missingCovers = names.length - covers.length;
    _wifiOnly = wifiOnly;
    await _render();
  }

  Future<void> _render() async {
    final covers = _covers;
    // 還在等封面，等到了會畫
    if (covers == null) return;
    final job = ++_job;
    setState(() {
      _rendering = true;
      _renderFailed = false;
      _saved = false;
      _exportError = null;
    });
    MemoryImage? image;
    try {
      image = MemoryImage(
        await ref.read(b50RendererProvider)(_dataOf(_user!), covers),
      );
    } catch (e) {
      debugPrint('[b50] render failed: ${e.runtimeType}');
    }
    if (!mounted || job != _job) return;
    final old = _image;
    setState(() {
      _image = image;
      _rendering = false;
      _renderFailed = image == null;
    });
    old?.evict();
  }

  void _setShowName(bool value) {
    setState(() => _showName = value);
    _render();
  }

  Future<void> _export({required bool save}) async {
    final Uint8List png = _image!.bytes;
    final job = _job;
    final exporter = ref.read(imageExporterProvider);
    final name = b50ImageFileName(_user!.region, _createdAt);
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    final ok = await (save
        ? exporter.save(png, name)
        : exporter.share([(png: png, name: name)]));
    if (!mounted) return;
    setState(() {
      _exporting = false;
      if (!ok) {
        _exportError = save
            ? '存檔失敗，請確認手機還有空間，再試一次。'
            : '打不開分享選單，請確認手機還有空間，再試一次。';
      }
      // 存檔途中換過圖的話，新的那張還沒存
      if (ok && save && job == _job) _saved = true;
    });
    if (ok && save) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('已存到相簿的「mai-app」')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return Scaffold(
      appBar: AppBar(
        title: Text(user == null ? 'B50 圖片' : 'B50 圖片 · ${user.region.label}'),
      ),
      body: SafeArea(
        bottom: user == null,
        child: user == null
            ? const Center(
                child: LoadingHint(loading: false, text: '沒有成績，不能產生圖片'),
              )
            : _preview(),
      ),
      // 放這裡，成功的提示（SnackBar）才會出現在按鈕上面，不會蓋住
      bottomNavigationBar: user == null ? null : _controls(user),
    );
  }

  Widget _preview() {
    final image = _image;
    if (_renderFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LoadingHint(loading: false, text: '圖片產生失敗'),
            OutlinedButton(onPressed: _render, child: const Text('再試一次')),
          ],
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        if (image != null)
          InteractiveViewer(
            maxScale: 6,
            child: Center(
              child: AspectRatio(
                aspectRatio: b50ImageWidth / b50ImageHeight,
                child: Image(
                  image: image,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  semanticLabel: 'B50 圖片，Rating ${_b50.total}',
                ),
              ),
            ),
          ),
        if (_rendering) ...[
          if (image != null)
            ColoredBox(color: MaiColors.of(context).bg.withValues(alpha: 0.7)),
          Center(
            child: LoadingHint(
              loading: true,
              text: _covers == null ? '準備封面 $_coverProgress' : '產生圖片…',
            ),
          ),
        ],
      ],
    );
  }

  Widget _controls(UserData user) {
    final colors = MaiColors.of(context);
    final support = ref.watch(imageExportSupportProvider).value;
    final canExport = _image != null && !_rendering && !_exporting;
    return Material(
      color: colors.tabBar,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xs,
            AppSpacing.xl,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              if (user.player != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_icon == null ? '顯示玩家名稱' : '顯示玩家名稱和大頭貼'),
                  value: _showName,
                  onChanged: _setShowName,
                ),
              if (_missingCovers > 0)
                StatusLine.warning(
                  message:
                      '有 $_missingCovers 張封面沒拿到，用色塊代替。'
                      '${_wifiOnly ? '現在只用 Wi-Fi 下載封面，可以在「設定」改。' : ''}',
                ),
              if (_exportError case final error?)
                StatusLine.error(message: error),
              if (support != null) _buttons(support, canExport),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buttons(ImageExportSupport support, bool enabled) {
    if (!support.share && !support.save) {
      return const StatusLine.warning(message: '這個平台還不能分享或存檔，請先用截圖。');
    }
    return Row(
      spacing: AppSpacing.md,
      children: [
        if (support.save)
          Expanded(
            child: OutlinedButton.icon(
              onPressed: enabled && !_saved ? () => _export(save: true) : null,
              icon: Icon(_saved ? Icons.check : Icons.download),
              label: Text(_saved ? '已儲存' : '存到相簿'),
            ),
          ),
        if (support.share)
          Expanded(
            child: FilledButton.icon(
              onPressed: enabled ? () => _export(save: false) : null,
              icon: const Icon(Icons.share),
              label: const Text('分享'),
            ),
          ),
      ],
    );
  }
}
