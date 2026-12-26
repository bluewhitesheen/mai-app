import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/domain/song_filters.dart';
import 'package:mai_app/domain/song_list.dart';

void main() {
  test('存了再讀回來一樣；版本可以改回全部', () {
    const filters = SongFilters(
      difficulties: {Difficulty.master, Difficulty.reMaster},
      levels: {'13+', '14'},
      versionId: 24,
      sort: SongSort.versionDesc,
      hideUnplayed: false,
    );
    final read = SongFilters.fromStored(filters.encode());
    expect(read.difficulties, filters.difficulties);
    expect(read.levels, filters.levels);
    expect(read.versionId, 24);
    expect(read.sort, SongSort.versionDesc);
    expect(read.hideUnplayed, isFalse);
    expect(read.withVersion(null).versionId, isNull);
  });

  test('沒存過或讀不懂：用預設值', () {
    for (final stored in [
      null,
      '',
      '[]',
      '{"difficulties":["x",1],"levels":3,"version":"a","sort":0}',
    ]) {
      final f = SongFilters.fromStored(stored);
      expect(f.difficulties, isEmpty);
      expect(f.levels, isEmpty);
      expect(f.versionId, isNull);
      expect(f.sort, SongSort.constantDesc);
      expect(f.hideUnplayed, isNull);
    }
  });
}
