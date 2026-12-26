import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/arcades/arcade.dart';
import '../../domain/arcade_list.dart';
import '../../providers/arcades_provider.dart';
import '../../providers/location_provider.dart';
import '../../widgets/widgets.dart';

class ArcadesScreen extends ConsumerStatefulWidget {
  const ArcadesScreen({super.key});

  @override
  ConsumerState<ArcadesScreen> createState() => _ArcadesScreenState();
}

class _ArcadesScreenState extends ConsumerState<ArcadesScreen> {
  final _search = TextEditingController();
  ArcadeCountry? _country;
  String? _region;
  GeoPoint? _location;
  bool _locating = false;
  String? _locationError;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final point = await ref.read(currentLocationProvider)();
      if (mounted) setState(() => _location = point);
    } on LocationException catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = switch (error.failure) {
          LocationFailure.denied => '沒有定位權限，可以到系統設定開啟，或用地區篩選',
          LocationFailure.disabled => '手機的定位功能沒有開',
          LocationFailure.unavailable => '現在拿不到位置，請再試一次',
        };
      });
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _openMap(Arcade arcade) async {
    final opened = await ref.read(openMapProvider)(arcadeMapUri(arcade));
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('打不開地圖，請再試一次')));
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(arcadesProvider);
    final catalog = data.value;
    final arcades = catalog?.arcades ?? const <Arcade>[];
    // 日本一區、台灣一區；區內照資料的順序（由北到南）。
    final regions = [
      for (final country in const [ArcadeCountry.jp, ArcadeCountry.tw])
        if (_country == null || _country == country)
          for (final region in {
            for (final arcade in arcades)
              if (arcade.country == country) arcade.region,
          })
            (country, region),
    ];
    final entries = buildArcadeList(
      arcades,
      query: _search.text,
      country: _country,
      region: _region,
      location: _location,
    );
    final small = AppText.small.copyWith(
      color: MaiColors.of(context).textMuted,
    );

    return AppScreen(
      title: '附近機廳',
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final entry = entries[i];
        return Column(
          children: [
            if (i > 0) const Divider(),
            _ArcadeRow(entry: entry, onOpenMap: () => _openMap(entry.arcade)),
          ],
        );
      },
      footer: [
        if (catalog != null)
          Text(
            '資料日期 ${catalog.sourceDate}\n'
            '機廳資料 © SEGA，由 JP-maimai-Net 整理；'
            '台灣中文名與機台資訊來自 Music Game Map',
            style: small,
          ),
      ],
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              onTapOutside: (_) =>
                  FocusManager.instance.primaryFocus?.unfocus(),
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: '搜尋機廳',
                border: OutlineInputBorder(),
              ),
            ),
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: OptionPicker<ArcadeCountry?>(
                    title: '國家',
                    value: _country,
                    options: [
                      const PickerOption(null, '全部', buttonLabel: '全部國家'),
                      for (final country in ArcadeCountry.values)
                        PickerOption(country, country.label),
                    ],
                    onChanged: (country) {
                      if (!mounted) return;
                      setState(() {
                        _country = country;
                        _region = null;
                      });
                    },
                  ),
                ),
                Expanded(
                  child: OptionPicker<String?>(
                    title: '地區',
                    value: _region,
                    options: [
                      const PickerOption(null, '全部', buttonLabel: '全部地區'),
                      for (final (country, region) in regions)
                        PickerOption(
                          region,
                          arcadeRegionLabel(region),
                          section: country.label,
                        ),
                    ],
                    onChanged: regions.isEmpty
                        ? null
                        : (region) {
                            if (mounted) {
                              setState(() => _region = region);
                            }
                          },
                  ),
                ),
              ],
            ),
            OutlinedButton(
              onPressed: _locating ? null : _locate,
              child: Text(_locating ? '定位中…' : '用目前位置'),
            ),
            if (_locationError case final message?) Text(message, style: small),
            if (catalog == null)
              LoadingHint(
                loading: !data.hasError,
                text: data.hasError ? '讀取機廳資料失敗，請重新開啟頁面再試一次' : '載入機廳資料…',
              )
            else if (entries.isEmpty)
              const LoadingHint(loading: false, text: '沒有符合的機廳'),
          ],
        ),
      ],
    );
  }
}

class _ArcadeRow extends StatelessWidget {
  const _ArcadeRow({required this.entry, required this.onOpenMap});

  final ArcadeListEntry entry;
  final VoidCallback onOpenMap;

  @override
  Widget build(BuildContext context) {
    final arcade = entry.arcade;
    final colors = MaiColors.of(context);
    final small = AppText.small.copyWith(color: colors.textMuted);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Text(
            arcade.nameZh ?? arcade.name,
            style: AppText.heading.copyWith(color: colors.text),
          ),
          if (arcade.nameZh != null) Text(arcade.name, style: small),
          Text(arcade.address, style: small),
          if (entry.distanceKm case final distance?)
            Text(arcadeDistanceLabel(distance), style: small),
          if (arcade.cabinets case final cabinets?)
            Text(
              'maimai $cabinets 台'
              '${arcade.cabinetsDate == null ? '' : '（${arcade.cabinetsDate}）'}',
              style: small,
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              onPressed: onOpenMap,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Google 地圖'),
            ),
          ),
        ],
      ),
    );
  }
}
