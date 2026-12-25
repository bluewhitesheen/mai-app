/// 機廳的人工修正，以來源的 sid 為鍵。
class ArcadeOverride {
  const ArcadeOverride({
    this.lat,
    this.lng,
    this.address,
    this.closed = false,
    this.reason,
  });

  final double? lat;
  final double? lng;

  /// 顯示用的地址。縣市仍從來源的英文地址判斷。
  final String? address;
  final bool closed;
  final String? reason;
}

// 來源（SEGA）的座標落在別的行政區或城市。除了另外註明的，正確位置都用店家地址
// 在 OpenStreetMap 查（2026-12-25）。
const Map<String, ArcadeOverride> arcadeOverrides = {
  '20079': ArcadeOverride(
    lat: 25.0455883,
    lng: 121.5027971,
    address: '台北市萬華區武昌街二段134號',
    reason: 'X50 MGS TAIPEI：來源是舊地址，座標在信義區',
  ),
  '19933': ArcadeOverride(
    lat: 23.0261789,
    lng: 120.1908153,
    reason: '湯姆熊台南海佃店：來源在北京海淀；位置取自店家的 Google 地圖連結',
  ),
  '20325': ArcadeOverride(
    lat: 25.0130550,
    lng: 121.5357053,
    reason: '哈啦星球公館二店：來源在徐州路；用隔壁羅斯福路四段 128 號',
  ),
  '20525': ArcadeOverride(
    lat: 25.0459630,
    lng: 121.5158379,
    reason: '力堡台北店：來源在三重',
  ),
  '19028': ArcadeOverride(
    lat: 24.9781107,
    lng: 121.5467767,
    reason: '湯姆熊新店裕隆城店：來源在板橋',
  ),
  '20505': ArcadeOverride(
    lat: 25.0706254,
    lng: 121.3651746,
    reason: 'GiGO 林口三井：來源在桃園龜山',
  ),
  '18728': ArcadeOverride(
    lat: 25.0684779,
    lng: 121.3645817,
    reason: '湯姆熊林口三井店（二館）：來源在金山',
  ),
  '19948': ArcadeOverride(
    lat: 24.1522668,
    lng: 120.6847123,
    reason: '湯姆熊台中中友店：來源在台中南區',
  ),
  '19606': ArcadeOverride(
    lat: 22.9863414,
    lng: 120.2330607,
    reason: '太鼓歡樂園（台南）：來源在台中后里；用中華東路二段 62 號',
  ),
  '19941': ArcadeOverride(
    lat: 22.9911067,
    lng: 120.2330381,
    reason: '湯姆熊南紡購物中心：來源在永康',
  ),
  '19667': ArcadeOverride(
    lat: 25.0597934,
    lng: 121.4494275,
    reason: '湯姆熊新莊宏匯店：來源在 5 公里外',
  ),
  '19954': ArcadeOverride(
    lat: 22.7299096,
    lng: 120.4040705,
    reason: 'Happy 100 義大店：來源在 3 公里外',
  ),
  '20135': ArcadeOverride(
    lat: 25.1691910,
    lng: 121.4450622,
    reason: '湯姆熊淡水大都會店：來源在 5 公里外',
  ),
  '19592': ArcadeOverride(
    lat: 22.6697919,
    lng: 120.3023988,
    reason: '湯姆熊漢神巨蛋店：來源在 2 公里外，和左營新光三越 2F 同一點',
  ),
  '19944': ArcadeOverride(
    lat: 22.6884719,
    lng: 120.3100475,
    reason: '湯姆熊左營新光三越 2F：來源在 2 公里外；用同棟 10F 的座標',
  ),
};
