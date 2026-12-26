import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../data/share/image_export.dart';
import '../../domain/rating.dart';
import '../../providers/cover_provider.dart';
import '../../providers/image_export_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../providers/network_provider.dart';
import '../../providers/user_data_provider.dart';
import '../../widgets/widgets.dart';
import 'score_image_data.dart';
import 'score_image_layout.dart';
import 'score_image_renderer.dart';
import 'score_image_viewer.dart';

class ScoreImageScreen extends ConsumerStatefulWidget {
  const ScoreImageScreen({super.key, this.region, this.now});

  final NetRegion? region;
  final DateTime? now;

  @override
  ConsumerState<ScoreImageScreen> createState() => _ScoreImageScreenState();
}

class _ScoreImageScreenState extends ConsumerState<ScoreImageScreen> {
  final _from = TextEditingController(text: '13.0');
  final _to = TextEditingController(text: '13.5');
  Set<Difficulty> _difficulties = const {};
  bool _hideUnplayed = true;

  NetRegion? _region;
  List<Chart>? _charts;
  Map<String, BestRecord> _records = const {};
  bool _loadFailed = false;
  ScoreImageRange? _range;
  ScoreImageSelection? _selection;
  ScoreImageLayout? _layout;

  ScoreImageCoverLoader? _job;
  bool _waitingForDownloads = false;
  String? _progress;
  String? _renderError;

  List<MemoryImage> _images = const [];
  List<ImageExportFile> _files = const [];
  int _missingCovers = 0;
  bool _wifiOnly = false;
  bool _exporting = false;
  int _saved = 0;
  String? _exportError;

  @override
  void initState() {
    super.initState();
    _region = widget.region ?? ref.read(viewedRegionProvider);
    _load();
  }

  Future<void> _load() async {
    try {
      if (_region == null) {
        await ref.read(netRegionReadyProvider.future);
        if (!mounted) return;
        _region = ref.read(netRegionProvider);
      }
      final data = await ref.read(regionUserDataProvider(_region!).future);
      if (!mounted) return;
      setState(() {
        _charts = List.unmodifiable(data.charts);
        _records = data.recordByChartId;
        _updatePlan();
      });
    } catch (e) {
      debugPrint('[score-image] load failed: ${e.runtimeType}');
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  @override
  void dispose() {
    _job?.cancel();
    _discardImages();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _discardImages() {
    for (final image in _images) {
      image.evict();
    }
    _images = const [];
    _files = const [];
    _saved = 0;
    _exportError = null;
  }

  void _change(VoidCallback change) => setState(() {
    _job?.cancel();
    _job = null;
    _progress = null;
    _renderError = null;
    _discardImages();
    change();
    _updatePlan();
  });

  void _updatePlan() {
    final range = scoreRangeError(_from.text, _to.text) == null
        ? (
            from: parseScoreConstant(_from.text)!,
            to: parseScoreConstant(_to.text)!,
          )
        : null;
    final selection = range == null
        ? null
        : selectScoreImageCharts(
            _charts!,
            _records,
            range: range,
            difficulties: _difficulties,
            hideUnplayed: _hideUnplayed,
          );
    _range = range;
    _selection = selection;
    _layout = selection == null ? null : paginateScoreImage(selection.sections);
  }

  Future<void> _generate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final layout = _layout!;
    final data = (
      range: _range!,
      difficulties: _difficulties,
      region: _region!,
      createdAt: widget.now ?? DateTime.now(),
    );
    final names = {
      for (final section in _selection!.sections)
        for (final entry in section.entries) ?entry.chart.imageName,
    };
    final job = ScoreImageCoverLoader();
    setState(() {
      _discardImages();
      _job = job;
      _renderError = null;
      _waitingForDownloads = names.isNotEmpty;
      _progress = names.isEmpty ? '產生圖片…' : '準備封面 0／${names.length}';
    });
    bool isCurrent() => mounted && identical(_job, job);
    Map<String, ui.Image> covers = const {};
    try {
      covers = await job.load(
        names,
        ref.read(coverStoreProvider),
        ((layout.cellSize - scoreImageCoverInset * 2) * layout.scale)
            .roundToDouble(),
        onProgress: (done, cachedOnly) {
          if (!isCurrent()) return;
          final label = cachedOnly ? '讀取現有封面' : '準備封面';
          setState(() => _progress = '$label ${done + 1}／${names.length}');
        },
      );
      if (!isCurrent()) return;
      setState(() {
        _waitingForDownloads = false;
        _progress = '產生圖片…';
      });
      final missing = names.length - covers.length;
      final wifiOnly =
          missing > 0 &&
          await ref.read(networkKindProvider)() == NetworkKind.mobile &&
          isCurrent() &&
          !await ref.read(mobileCoversProvider.future);
      if (!isCurrent()) return;
      final renderer = ref.read(scoreImageRendererProvider);
      final files = <ImageExportFile>[];
      final count = layout.pages.length;
      for (var i = 0; i < count; i++) {
        setState(() => _progress = '產生圖片 ${i + 1}／$count');
        final png = await renderer(data, layout, i, covers);
        if (!isCurrent()) return;
        files.add((png: png, name: scoreImageFileName(data, i, count)));
      }
      setState(() {
        _files = files;
        _images = [for (final file in files) MemoryImage(file.png)];
        _missingCovers = missing;
        _wifiOnly = wifiOnly;
      });
    } catch (e) {
      debugPrint('[score-image] render failed: ${e.runtimeType}');
      if (isCurrent()) setState(() => _renderError = '圖片產生失敗，請再試一次。');
    } finally {
      for (final image in covers.values) {
        image.dispose();
      }
      if (isCurrent()) {
        setState(() {
          _job = null;
          _progress = null;
        });
      }
    }
  }

  void _useCached() {
    _job?.useCached();
    setState(() {
      _waitingForDownloads = false;
      _progress = '讀取現有封面…';
    });
  }

  Future<void> _export({required bool save}) async {
    final exporter = ref.read(imageExporterProvider);
    final files = _files;
    setState(() {
      _exporting = true;
      _exportError = null;
    });
    if (save) {
      while (_saved < files.length) {
        final file = files[_saved];
        final ok = await exporter.save(file.png, file.name);
        if (!mounted) return;
        if (!ok) {
          _exportError = '已存 $_saved／${files.length} 張。存檔失敗，請確認手機還有空間，再試一次。';
          break;
        }
        _saved++;
      }
      if (_saved == files.length) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text('已將 $_saved 張存到相簿的「mai-app」')));
      }
    } else {
      final ok = await exporter.share(files);
      if (!mounted) return;
      if (!ok) _exportError = '打不開分享選單，請確認手機還有空間，再試一次。';
    }
    setState(() => _exporting = false);
  }

  @override
  Widget build(BuildContext context) {
    final region = _region;
    final selection = _selection;
    final rangeError = scoreRangeError(_from.text, _to.text);
    return Scaffold(
      appBar: AppBar(
        title: Text(region == null ? '成績圖' : '成績圖 · ${region.label}'),
      ),
      body: SafeArea(
        child: _charts == null
            ? Center(
                child: LoadingHint(
                  loading: !_loadFailed,
                  text: _loadFailed ? '讀取歌曲或成績失敗，請重新開啟成績圖。' : '載入歌曲與成績…',
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const Text('定數範圍', style: AppText.heading),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    spacing: AppSpacing.md,
                    children: [
                      Expanded(child: _constantField(_from, '從')),
                      Expanded(child: _constantField(_to, '到')),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _DifficultyButtons(
                    selected: _difficulties,
                    onChanged: _exporting
                        ? null
                        : (value) => _change(() => _difficulties = value),
                  ),
                  SwitchListTile(
                    title: const Text('隱藏未遊玩'),
                    contentPadding: EdgeInsets.zero,
                    value: _hideUnplayed,
                    onChanged: _exporting
                        ? null
                        : (value) => _change(() => _hideUnplayed = value),
                  ),
                  if (rangeError != null) StatusLine.error(message: rangeError),
                  if (selection != null) ...[
                    Text(
                      '符合條件 ${selection.total} 個譜面，已遊玩 ${selection.played} 個',
                      style: AppText.body,
                    ),
                    if (_charts!.isEmpty)
                      const StatusLine.warning(message: '沒有歌曲資料可以產生成績圖。')
                    else if (selection.total == 0)
                      const StatusLine.warning(message: '沒有符合定數範圍與難度的譜面。')
                    else if (selection.sections.isEmpty)
                      const StatusLine.warning(
                        message: '符合條件的譜面都還沒遊玩。關閉「隱藏未遊玩」即可產生。',
                      )
                    else if (_layout == null)
                      const StatusLine.warning(
                        message: '三張圖片放不下，請縮小定數範圍、選擇難度或隱藏未遊玩。',
                      ),
                  ],
                  const SizedBox(height: AppSpacing.sm),
                  FilledButton(
                    onPressed: _layout == null || _job != null || _exporting
                        ? null
                        : _generate,
                    child: const Text('產生'),
                  ),
                  if (_progress case final progress?) ...[
                    LoadingHint(loading: true, text: progress),
                    if (_waitingForDownloads)
                      OutlinedButton(
                        onPressed: _useCached,
                        child: const Text('先用現有的產生'),
                      ),
                  ],
                  if (_renderError case final error?)
                    StatusLine.error(message: error),
                  if (_images.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    if (_missingCovers > 0)
                      StatusLine.warning(
                        message:
                            '有 $_missingCovers 張封面沒拿到，用色塊代替。'
                            '${_wifiOnly ? '現在只用 Wi-Fi 下載封面，可以在「設定」改。' : ''}',
                      ),
                    _ScoreImagePreview(
                      key: ObjectKey(_images),
                      images: _images,
                    ),
                  ],
                ],
              ),
      ),
      bottomNavigationBar: _images.isEmpty ? null : _exportBar(),
    );
  }

  Widget _constantField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        enabled: !_exporting,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        onChanged: (_) => _change(() {}),
        onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      );

  Widget _exportBar() {
    final support = ref.watch(imageExportSupportProvider).value;
    final savedAll = _saved == _files.length;
    return Material(
      color: MaiColors.of(context).tabBar,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_exportError case final error?)
                StatusLine.error(message: error),
              if (support case (share: false, save: false))
                const StatusLine.warning(message: '這個平台還不能分享或存檔，請先用截圖。'),
              if (support != null)
                Row(
                  spacing: AppSpacing.md,
                  children: [
                    if (support.save)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exporting || savedAll
                              ? null
                              : () => _export(save: true),
                          icon: Icon(savedAll ? Icons.check : Icons.download),
                          label: Text(savedAll ? '已儲存' : '存到相簿'),
                        ),
                      ),
                    if (support.share)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _exporting
                              ? null
                              : () => _export(save: false),
                          icon: const Icon(Icons.share),
                          label: const Text('分享'),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 五個難度按鈕排一列，可以多選；都沒選是全部。
class _DifficultyButtons extends StatelessWidget {
  const _DifficultyButtons({required this.selected, required this.onChanged});

  final Set<Difficulty> selected;
  final ValueChanged<Set<Difficulty>>? onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: AppSpacing.sm,
    children: [
      for (final d in scoreImageDifficulties)
        Expanded(child: _button(MaiColors.of(context), d)),
    ],
  );

  Widget _button(MaiColors colors, Difficulty d) {
    final on = selected.contains(d);
    final color = colors.difficulty(d);
    return Semantics(
      selected: on,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 48),
          backgroundColor: on ? color : Colors.transparent,
          foregroundColor: on ? colors.onBadge : color,
          side: BorderSide(color: color, width: 1.5),
        ),
        onPressed: onChanged == null
            ? null
            : () => onChanged!(
                on ? ({...selected}..remove(d)) : {...selected, d},
              ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(difficultyShortLabel(d)),
        ),
      ),
    );
  }
}

class _ScoreImagePreview extends StatefulWidget {
  const _ScoreImagePreview({super.key, required this.images});

  final List<MemoryImage> images;

  @override
  State<_ScoreImagePreview> createState() => _ScoreImagePreviewState();
}

class _ScoreImagePreviewState extends State<_ScoreImagePreview> {
  int _index = 0;

  void _open(int index) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          ScoreImageViewer(images: widget.images, initialIndex: index),
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * 0.55,
    child: Stack(
      children: [
        PageView.builder(
          onPageChanged: (value) => setState(() => _index = value),
          itemCount: widget.images.length,
          itemBuilder: (context, i) => GestureDetector(
            onTap: () => _open(i),
            child: Image(
              image: widget.images[i],
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              semanticLabel: '成績圖第 ${i + 1} 張，點一下放大',
            ),
          ),
        ),
        if (widget.images.length > 1)
          Positioned(
            top: 0,
            right: 0,
            child: IgnorePointer(
              child: Pill(label: '${_index + 1}/${widget.images.length}'),
            ),
          ),
      ],
    ),
  );
}
