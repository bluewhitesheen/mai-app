import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_app/data/net/cover_store.dart';
import 'package:mai_app/data/net/net_regions.dart';
import 'package:mai_app/domain/rating.dart';
import 'package:mai_app/features/image_rendering/image_rendering.dart';
import 'package:mai_app/features/score_image/score_image_data.dart';
import 'package:mai_app/features/score_image/score_image_layout.dart';
import 'package:mai_app/features/score_image/score_image_painter.dart';
import 'package:mai_app/features/score_image/score_image_renderer.dart';
import 'package:mai_app/providers/catalog_provider.dart';

import '../support/app_overrides.dart';
import '../support/real_fonts.dart';

Future<void> _loadPreviewFonts() async {
  await loadRoboto();
  if (!Platform.isWindows || Platform.environment['SCORE_IMAGE_OUT'] == null) {
    return;
  }
  final windows = Platform.environment['SystemRoot'];
  for (final name in ['NotoSansTC-VF.ttf', 'msjh.ttc']) {
    final file = File('$windows/Fonts/$name');
    if (!file.existsSync()) continue;
    final loader = FontLoader(scoreImageCjkFont)
      ..addFont(file.readAsBytes().then(ByteData.sublistView));
    await loader.load();
    break;
  }
}

Future<ui.Image> _fakeCover(int i, int side) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final colors = [
    const ui.Color(0xff874ec9),
    const ui.Color(0xff147c8f),
    const ui.Color(0xffbd4d78),
    const ui.Color(0xff828742),
    const ui.Color(0xff304880),
    const ui.Color(0xff9e504a),
  ];
  final size = side.toDouble();
  canvas
    ..drawColor(colors[i % colors.length], ui.BlendMode.src)
    ..drawCircle(
      ui.Offset(size * (0.2 + i % 5 * 0.12), size * 0.35),
      size * 0.29,
      ui.Paint()..color = colors[(i + 1) % colors.length],
    )
    ..drawRect(
      ui.Rect.fromLTWH(0, size * (0.55 + i % 4 * 0.07), size, size * 0.06),
      ui.Paint()..color = const ui.Color(0xfff0dfb4),
    );
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(side, side);
  } finally {
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadPreviewFonts);

  test('用國際版目錄畫 13.0～13.5 的已遊玩及全部成績圖', () async {
    final container = ProviderContainer(
      overrides: testAppOverrides(
        importer: fixtureImporter('assets/catalog.json'),
      ),
    );
    addTearDown(container.dispose);
    final charts = await container.read(
      regionChartsProvider(NetRegion.intl).future,
    );
    final ScoreImageData data = (
      range: (from: 130, to: 135),
      difficulties: {},
      region: NetRegion.intl,
      createdAt: DateTime(2026, 12, 26, 15, 30, 45),
    );
    final records = {
      for (final (i, chart) in charts.indexed)
        if (i % 5 < 3)
          chart.id: BestRecord(
            chart: chart,
            achievement: 95 + (i * 7919 % 56000) / 10000,
            combo: ComboMark.values[i ~/ 5 % ComboMark.values.length],
          ),
    };
    final path = Platform.environment['SCORE_IMAGE_OUT'];
    final out = path == null ? null : Directory(path);
    final local = out != null && Directory('${out.path}/covers').existsSync()
        ? Directory('${out.path}/covers')
        : null;
    final sources = local == null
        ? const <String, CoverSource>{}
        : parseCoverNames(File('assets/cover_names.txt').readAsStringSync());
    await out?.create(recursive: true);

    for (final hide in [true, false]) {
      final selection = selectScoreImageCharts(
        charts,
        records,
        range: data.range,
        difficulties: data.difficulties,
        hideUnplayed: hide,
      );
      expect(selection.played, greaterThan(0));
      expect(selection.total, greaterThan(selection.played));
      expect(selection.sections.any((section) => section.sss > 0), isTrue);
      expect({
        for (final section in selection.sections)
          for (final entry in section.entries) ?entry.record?.combo,
      }, unorderedEquals(ComboMark.values));
      expect(
        selection.sections.fold(
          0,
          (sum, section) => sum + section.entries.length,
        ),
        hide ? selection.played : selection.total,
      );
      final layout = paginateScoreImage(selection.sections)!;
      final side = ((layout.cellSize - 2 * scoreImageCoverInset) * layout.scale)
          .round();
      final names = {
        for (final section in selection.sections)
          for (final entry in section.entries) ?entry.chart.imageName,
      };
      final fake = <ui.Image>[];
      final covers = <String, ui.Image>{};
      final owned = <ui.Image>[];
      try {
        for (var i = 0; i < 18; i++) {
          fake.add(await _fakeCover(i, side));
        }
        for (final (i, name) in names.indexed) {
          ui.Image? image;
          if (local != null) {
            for (final fileName in [name, ?sources[name]?.fileName]) {
              final file = File('${local.path}/$fileName');
              if (file.existsSync()) {
                image = await decodeImageCover(file, side.toDouble());
              }
              if (image != null) break;
            }
          }
          if (image != null) {
            owned.add(image);
            covers[name] = image;
          } else {
            covers[name] = fake[i % fake.length];
          }
        }
        for (final (i, page) in layout.pages.indexed) {
          final png = await renderScoreImagePage(data, layout, i, covers);
          final header = ByteData.sublistView(png);
          expect(
            header.getUint32(16),
            (scoreImageWidth * layout.scale).round(),
          );
          expect(header.getUint32(20), (page.height * layout.scale).round());
          expect(header.getUint32(20), lessThanOrEqualTo(scoreImagePixelLimit));
          if (out != null) {
            final name = scoreImageFileName(data, i, layout.pages.length);
            await File('${out.path}/${hide ? 'played' : 'all'}_$name')
                .writeAsBytes(png);
          }
        }
      } finally {
        for (final image in [...fake, ...owned]) {
          image.dispose();
        }
      }
    }
  });
}
