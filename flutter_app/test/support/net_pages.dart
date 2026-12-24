// 同步測試用的假成績頁（曲名、成績都是編的）。
import 'package:mai_app/data/net/net_record_parser.dart';
import 'package:mai_app/data/net/net_records_fetcher.dart';

/// 成績清單頁上的一個 MASTER 譜面；沒給 [achievement] 是沒玩過。
NetRecord netRecord(
  String title, {
  int? achievement,
  String type = 'dx',
  String? category,
  String? fc,
}) => NetRecord(
  title: title,
  difficulty: 'master',
  type: type,
  level: '13',
  category: category,
  achievement: achievement,
  fc: fc,
);

/// 五個難度的頁面：[masters] 放在 MASTER，其他難度是空的。
List<NetRecordPageResult> netPages(List<NetRecord> masters) => [
  for (final spec in netRecordPages)
    NetRecordPageResult(
      spec: spec,
      records: spec.difficulty == 'master' ? masters : const [],
    ),
];
