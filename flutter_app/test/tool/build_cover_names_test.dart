import 'package:flutter_test/flutter_test.dart';

import '../../tool/build_cover_names.dart';

void main() {
  List<Map<String, String>> songs(List<String> names) => [
    for (final n in names) {'image_url': '$n.png'},
  ];
  const a = 'aaaaaaaaaaaaaaaa', b = 'bbbbbbbbbbbbbbbb', c = 'cccccccccccccccc';

  test('兩區合併、排序、去重，只有日版有的加標記', () {
    expect(buildCoverNames(songs([c, a, a]), songs([b, a])), '$a\n$b\n$c jp\n');
  });

  test('看不懂的檔名：停下來', () {
    expect(
      () => buildCoverNames(songs(['../x']), songs([a])),
      throwsFormatException,
    );
  });
}
