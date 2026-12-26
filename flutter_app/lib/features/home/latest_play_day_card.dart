import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../domain/dates.dart';
import '../../domain/history.dart';
import '../../widgets/widgets.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// 首頁「最近遊玩」卡
/// 整張卡可以點（[onTap]），進紀錄分頁。
class LatestPlayDayCard extends StatelessWidget {
  const LatestPlayDayCard({
    super.key,
    required this.day,
    this.startHour = 0,
    required this.now,
    required this.onTap,
  });

  final PlayDay day;
  final int startHour;
  final DateTime now;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = MaiColors.of(context);
    final newBest = day.newBestCount;
    final date = day.date;
    final relative = relativeDayLabel(date, now: playDay(now, startHour));
    final month = date.month.toString().padLeft(2, '0');
    final dayOfMonth = date.day.toString().padLeft(2, '0');
    final weekday = _weekdays[date.weekday - 1];
    final start = hhmm(day.credits.last.start);
    final time = day.playCount == 1
        ? start
        : '$start – ${hhmm(day.credits.first.end)}';
    final songs = day.firstPlaysBySong.toList();
    return AppCard(
      onTap: onTap,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            Text(
              '最近遊玩',
              style: AppText.small.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.accent,
              ),
            ),
            Expanded(
              child: Text(
                '$relative．${date.year}/$month/$dayOfMonth $weekday',
                textAlign: TextAlign.right,
                style: AppText.small.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ),
        Text(
          time,
          style: AppText.title
              .merge(AppText.number)
              .copyWith(color: colors.text),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            Pill(label: '${songs.length} 首 · ${day.playCount} 次'),
            Pill(label: '${day.credits.length} 道'),
            if (newBest > 0)
              Pill(label: '新紀錄 $newBest', tone: PillTone.positive),
          ],
        ),
        _CoverStrip(
          covers: [
            for (final song in songs)
              Semantics(
                label: song.title,
                child: Jacket(
                  title: song.title,
                  imageName: song.imageName,
                  size: _coverSize,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

const double _coverSize = 30;

/// 一排封面：放得下就不動，放不下就慢慢往左捲，頭尾相接一直循環。
///
/// 手指滑動時停下來，放開一會兒再繼續。系統關掉動畫或開著螢幕報讀時不自動捲、
/// 不循環，只能用手滑。
class _CoverStrip extends StatelessWidget {
  const _CoverStrip({required this.covers});

  final List<Widget> covers;

  @override
  Widget build(BuildContext context) {
    final still = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(spacing: AppSpacing.xs, children: covers),
    );
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      return still;
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = covers.length * _LoopingCovers.extent - AppSpacing.xs;
        return width <= constraints.maxWidth
            ? still
            : _LoopingCovers(covers: covers);
      },
    );
  }
}

class _LoopingCovers extends StatefulWidget {
  const _LoopingCovers({required this.covers});

  final List<Widget> covers;

  /// 一張封面加間隔的寬度。
  static const double extent = _coverSize + AppSpacing.xs;

  @override
  State<_LoopingCovers> createState() => _LoopingCoversState();
}

class _LoopingCoversState extends State<_LoopingCovers> {
  /// 每秒捲多少。
  static const _speed = 15.0;

  /// 一開始停多久才捲。
  static const _startPause = Duration(seconds: 2);

  /// 手指放開、滑動停下來後，停多久再繼續捲。
  static const _resumePause = Duration(milliseconds: 500);

  /// 一次排多久的動畫；捲完會再排下一次。
  static const _run = Duration(hours: 1);

  final _controller = ScrollController(keepScrollOffset: false);
  Timer? _resume;

  @override
  void initState() {
    super.initState();
    _scrollAfter(_startPause);
  }

  @override
  void dispose() {
    _resume?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _scrollAfter(Duration pause) {
    _resume?.cancel();
    _resume = Timer(pause, () {
      if (!_controller.hasClients) return;
      _controller.animateTo(
        _controller.offset + _speed * _run.inSeconds,
        duration: _run,
        curve: Curves.linear,
      );
    });
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification) _resume?.cancel();
    if (notification is ScrollEndNotification) _scrollAfter(_resumePause);
    // 不往外傳，外層的頁面不用知道這排在捲。
    return true;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _coverSize,
    child: NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      // 沒有 itemCount，捲到底就從第一張接下去。
      child: ListView.builder(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        itemExtent: _LoopingCovers.extent,
        itemBuilder: (_, i) => Align(
          alignment: Alignment.centerLeft,
          child: widget.covers[i % widget.covers.length],
        ),
      ),
    ),
  );
}
