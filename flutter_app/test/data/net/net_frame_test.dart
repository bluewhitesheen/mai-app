// Frame 頁：讀的是最上面「使用中」的那一個，不是下面清單的第一個。
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/net_frame.dart';

const _base = 'https://maimaidx-eng.com/maimai-mobile/img';

/// 照國際版頁面的結構（2026-12-25），內容是假的。
String _page({bool setting = true}) =>
    '''
<div class="town_block m_15 p_15 t_l">
  ${setting ? '''
  <div class="see_through_block collection_setting_block p_r m_t_10 p_10 f_0">
    <img src="$_base/line_01.png" class="w_396" />
    <div class="p_r">
      <img loading="lazy" src="$_base/Frame/using.png" class="w_396 m_r_10 "/>
      <img src="$_base/collection_setting.png" class="collection_setting_img"/>
    </div>
  </div>''' : ''}
</div>
<div class="see_through_block p_r m_t_10 p_10 f_0">
  <img loading="lazy" src="$_base/Frame/other.png" class="w_396 m_r_10 "/>
</div>''';

void main() {
  test('讀出使用中的 Frame', () {
    expect(parseFrameImage(_page()), '$_base/Frame/using.png');
  });

  test('沒有使用中的那一塊：丟 FormatException，不拿清單裡的', () {
    expect(() => parseFrameImage(_page(setting: false)), throwsFormatException);
  });
}
