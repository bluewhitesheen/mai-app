import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/net/net_regions.dart';
import '../../providers/import_provider.dart';
import '../../providers/net_region_provider.dart';
import '../../widgets/widgets.dart';
import 'chrome_guide_sketches.dart';

/// 書籤的名稱：教學叫玩家取這個，之後在網址列輸入它。
const String bookmarkName = 'maisync';

/// 教學頁（`/sync/chrome`）：在手機 Chrome 裝匯出書籤、執行、把成績檔傳給 mai-app。
///
/// 步驟是在 Galaxy A56、Chrome 158 上實際走過的。這裡選的伺服器只決定打開哪個官網，
/// 不會改 app 目前的伺服器（匯入時會照檔案切換）。
class ChromeGuideScreen extends ConsumerStatefulWidget {
  const ChromeGuideScreen({super.key});

  @override
  ConsumerState<ChromeGuideScreen> createState() => _ChromeGuideScreenState();
}

class _ChromeGuideScreenState extends ConsumerState<ChromeGuideScreen> {
  /// 還沒選過就跟 app 目前的伺服器一樣。
  NetRegion? _picked;
  bool _copied = false;
  String? _copyError;
  String? _openError;

  Future<void> _copy() async {
    var ok = false;
    try {
      final code = await ref.read(bookmarkletProvider.future);
      await Clipboard.setData(ClipboardData(text: code));
      ok = true;
    } catch (e) {
      debugPrint('[guide] copy failed: ${e.runtimeType}');
    }
    if (!mounted) return;
    setState(() {
      _copied = ok;
      _copyError = ok ? null : '複製失敗，請再試一次。';
    });
  }

  Future<void> _openSite(NetRegion region) async {
    final opened = await ref.read(shareInboxProvider).openOfficialSite(region);
    if (!mounted) return;
    setState(() {
      _openError = opened ? null : '打不開瀏覽器。請自己打開 Chrome，前往 ${region.host}。';
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final note = AppText.small.copyWith(color: colors.textSecondary);
    final NetRegion region = _picked ?? ref.watch(activeNetRegionProvider);
    final openSite = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        OutlinedButton.icon(
          onPressed: () => _openSite(region),
          icon: const Icon(Icons.open_in_browser),
          label: Text('打開${region.label}官網'),
        ),
        if (_openError case final error?) StatusLine.error(message: error),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: const Text('在 Chrome 匯出')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.lg,
            children: [
              Text(
                '在 Chrome 裝一個書籤，它會從官網抓你的成績，做成檔案傳給 mai-app。'
                '書籤只要裝一次，國際版和日版共用。',
                style: AppText.body.copyWith(color: colors.text),
              ),
              Segmented<NetRegion>(
                value: region,
                onChanged: (r) => setState(() {
                  _picked = r;
                  _openError = null;
                }),
                options: [
                  for (final r in NetRegion.values) SegmentOption(r, r.label),
                ],
              ),
              _Steps(
                title: '第一次：裝書籤',
                steps: [
                  _Step(
                    '複製書籤程式碼。',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.sm,
                      children: [
                        FilledButton.icon(
                          onPressed: _copy,
                          icon: Icon(_copied ? Icons.check : Icons.copy),
                          label: Text(_copied ? '已複製，可再按一次' : '複製書籤程式碼'),
                        ),
                        if (_copyError case final error?)
                          StatusLine.error(message: error),
                      ],
                    ),
                  ),
                  _Step(
                    '用 Chrome 打開官網，這時還不用登入。'
                    '打開的不是 Chrome 的話，請先安裝 Chrome。',
                    child: openSite,
                  ),
                  const _Step(
                    '點右上角的三個點，再點星號，把這一頁加入書籤。',
                    child: ChromeMenuSketch(),
                  ),
                  const _Step(
                    '再點一次三個點和星號，打開「編輯書籤」。'
                    '沒有打開的話，點三個點、「書籤」，找到剛加的那一筆，選「編輯」。',
                  ),
                  const _Step(
                    '名稱改成 $bookmarkName。把網址全部刪掉，貼上剛才複製的程式碼。'
                    '最後按左上角返回，就存好了。',
                    child: EditBookmarkSketch(name: bookmarkName),
                  ),
                ],
              ),
              _Steps(
                title: '每次匯出',
                steps: [
                  _Step('打開官網並登入，LINE、X、passkey 都可以。', child: openSite),
                  const _Step(
                    '登入後，在同一頁點網址列，輸入 $bookmarkName，不要按 Enter。'
                    '往下找有星號、網址是 javascript 開頭的那一筆，點它。'
                    '它排在搜尋建議後面，大約第 7 筆。',
                    child: AddressBarSketch(name: bookmarkName),
                  ),
                  const _Step('等 7 頁都抓完，大約 30 秒。這時不要切換 app 或關螢幕。'),
                  const _Step(
                    '按「傳到 mai-app」，在分享選單選 mai-app。'
                    '第一次可能找不到，把 app 那一列滑到最後，點「更多」再往下找。',
                    child: ShareSketch(),
                  ),
                  const _Step('回到 mai-app，確認內容後按「匯入」。'),
                ],
              ),
              AppCard(
                children: [
                  Text(
                    '沒有成功的話',
                    style: AppText.heading.copyWith(color: colors.text),
                  ),
                  Text('從書籤清單點沒有作用，一定要從網址列點。', style: note),
                  Text('登入後幾分鐘沒動就會過期。回官網首頁重新登入，再執行一次書籤。', style: note),
                  Text('點了沒反應，或顯示「書籤不完整」：重新複製，把書籤的網址全部刪掉再貼一次。', style: note),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 一組步驟：卡片、標題、編號 1 起算。
class _Steps extends StatelessWidget {
  const _Steps({required this.title, required this.steps});

  final String title;
  final List<_Step> steps;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    return AppCard(
      spacing: AppSpacing.lg,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.heading.copyWith(color: colors.text),
          ),
        ),
        for (final (i, step) in steps.indexed)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [
                  Text(
                    '${i + 1}.',
                    style: AppText.body
                        .merge(AppText.number)
                        .copyWith(
                          color: colors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  Expanded(
                    child: Text(
                      step.text,
                      style: AppText.body.copyWith(color: colors.text),
                    ),
                  ),
                ],
              ),
              ?step.child,
            ],
          ),
      ],
    );
  }
}

/// 一個步驟：說明，下面可以放按鈕或示意圖。
class _Step {
  const _Step(this.text, {this.child});

  final String text;
  final Widget? child;
}
