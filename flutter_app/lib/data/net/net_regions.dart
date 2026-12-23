/// maimai DX NET 入口（原型 `app/src/data/net.ts`）。官方沒有 API，
/// 同步要在 WebView 登入後抓 HTML 解析（T12 起）。台灣、港澳等地用國際版。
library;

enum NetRegion {
  intl(
    label: '國際版',
    host: 'maimaidx-eng.com',
    home: 'https://maimaidx-eng.com/',
  ),
  jp(label: '日版', host: 'maimaidx.jp', home: 'https://maimaidx.jp/');

  const NetRegion({
    required this.label,
    required this.host,
    required this.home,
  });

  /// 畫面上顯示的名稱（同步頁、設定頁）
  final String label;
  final String host;

  /// 登入頁網址
  final String home;
}

/// 預設伺服器：台灣、港澳玩家用國際版。同步頁可以改選日版（T12b，
/// `netRegionProvider`），已登入時以 session 的區域為準。
const NetRegion defaultNetRegion = NetRegion.intl;

/// 用 [NetRegion.name]（`intl`／`jp`）找區域；null 或認不得的名稱回 null。
NetRegion? netRegionByName(String? name) =>
    name == null ? null : NetRegion.values.asNameMap()[name];
