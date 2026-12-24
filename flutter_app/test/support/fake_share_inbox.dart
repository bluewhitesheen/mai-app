// 匯入測試用的假收件匣和假匯出檔（玩家、成績都是編的）。
import 'dart:async';

import 'package:mai_app/data/import/export_file.dart';
import 'package:mai_app/data/import/share_inbox.dart';
import 'package:mai_app/data/net/net_player_parser.dart';
import 'package:mai_app/data/net/net_playlog_parser.dart';
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_regions.dart';

import 'net_pages.dart';

/// 假的收件匣：[put] 放東西進去並通知；建立時給 [item] 就是冷啟動時已經有的。
class FakeShareInbox implements ShareInbox {
  FakeShareInbox([this.item]);

  SharedItem? item;
  bool canOpen = true;
  final List<NetRegion> opened = [];
  final StreamController<void> _arrivals = StreamController.broadcast();

  void put(SharedItem next) {
    item = next;
    _arrivals.add(null);
  }

  @override
  Future<SharedItem?> take() async {
    final taken = item;
    item = null;
    return taken;
  }

  @override
  Stream<void> get arrivals => _arrivals.stream;

  @override
  Future<bool> openOfficialSite(NetRegion region) async {
    opened.add(region);
    return canOpen;
  }
}

/// 假的匯出檔。歌曲資料用 `catalog_sample.json` 時，`Saika` 對得到歌曲。
ExportFile exportFile({
  NetRegion region = NetRegion.intl,
  required DateTime exportedAt,
  String name = 'テスト',
  int rating = 300,
  List<NetRecord>? records,
  List<NetPlay> plays = const [],
}) => ExportFile(
  region: region,
  exportedAt: exportedAt,
  player: NetPlayer(name: name, rating: rating),
  pages: netPages(records ?? [netRecord('Saika', achievement: 1000000)]),
  plays: plays,
);
