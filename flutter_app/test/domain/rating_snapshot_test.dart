import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating_snapshot.dart';

RatingSnapshot snap(DateTime at, int total, {int newTotal = 0}) =>
    RatingSnapshot(
      takenAt: at,
      total: total,
      newTotal: newTotal,
      oldTotal: total - newTotal,
    );

void main() {
  final now = DateTime(2026, 12, 22, 15);

  group('sortSnapshots', () {
    test('依時間排序，同時間維持原順序', () {
      final t = DateTime(2026, 12, 1);
      final a = snap(t, 1);
      final b = snap(t, 2);
      final c = snap(t.subtract(const Duration(days: 1)), 3);
      expect(sortSnapshots([a, b, c]), [c, a, b]);
      expect(sortSnapshots([b, a, c]), [c, b, a]);
    });
  });

  group('latestRatingChange', () {
    test('少於 2 筆或從沒變過：null', () {
      expect(latestRatingChange([]), isNull);
      expect(latestRatingChange([snap(now, 15000)]), isNull);
      expect(
        latestRatingChange([
          snap(DateTime(2026, 12, 1), 15000),
          snap(DateTime(2026, 12, 2), 15000),
        ]),
        isNull,
      );
    });

    test('跳過最近沒變的同步，回傳最後一次變動', () {
      final changedAt = DateTime(2026, 12, 19, 22);
      final change = latestRatingChange([
        snap(DateTime(2026, 12, 21, 22), 15192),
        snap(DateTime(2026, 12, 10, 22), 15180),
        snap(changedAt, 15192),
        snap(DateTime(2026, 12, 15, 22), 15188),
      ])!;
      expect(change.delta, 4);
      expect(change.at, changedAt);
    });

    test('下降是負的', () {
      final change = latestRatingChange([
        snap(DateTime(2026, 12, 1), 15200),
        snap(DateTime(2026, 12, 2), 15190),
      ])!;
      expect(change.delta, -10);
    });
  });

  test('formatSignedDelta、formatMonthDay', () {
    expect(formatSignedDelta(4), '+4');
    expect(formatSignedDelta(-3), '-3');
    expect(formatSignedDelta(0), '±0');
    expect(formatMonthDay(DateTime(2026, 12, 19, 23)), '12/19');
    expect(formatMonthDay(DateTime(2027, 1, 5)), '1/5');
  });
}
