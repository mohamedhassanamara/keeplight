import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/core/motion.dart';
import 'package:intercept/domain/game.dart';
import 'package:intercept/features/coast/coast.dart';
import 'package:intercept/features/coast/returned.dart';
import 'package:intercept/features/companion/gale.dart';

/// Paints the coast and its inhabitants to PNG files, to look at them.
/// OUT=/folder flutter test tool/look/coast_test.dart
void main() {
  final out = Platform.environment['OUT']!;
  Future<void> save(String name, Size size, void Function(Canvas) draw) async {
    final r = ui.PictureRecorder();
    draw(Canvas(r));
    final img = r.endRecording().toImageSync(
      size.width.round(),
      size.height.round(),
    );
    final b = await img.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(b!.buffer.asUint8List());
  }

  testWidgets('coast', (tester) async {
    await tester.runAsync(() async {
      final clock = SceneClock(tester, at: 5);
      CoastState st(
        int days,
        int lanterns, {
        ShopItem coast = ShopItem.coastHome,
        ShopItem house = ShopItem.houseClassic,
      }) => CoastState(
        days: days,
        lanterns: lanterns,
        coast: coast,
        house: house,
        returned: newlyReturned(
          {},
          CoastCounts(
            days: days,
            lanterns: lanterns,
            lessons: days ~/ 2,
            checkIns: days ~/ 2,
          ),
        ).toSet(),
      );
      Future<void> shot(String n, CoastState s, double hour, [Weather? w]) =>
          save(n, const Size(390, 700), (c) {
            c.clipRect(const Rect.fromLTWH(0, 0, 390, 700));
            CoastPainter(
              clock: clock,
              change: const AlwaysStoppedAnimation(1),
              from: s,
              to: s,
              hour: hour,
              horizon: .62,
              zoom: 1,
              weather: w == null ? null : ValueNotifier(w),
            ).paint(c, const Size(390, 700));
          });
      await shot('a1_day1_night', st(0, 1), 22);
      await shot('a2_day30_night', st(30, 24), 22);
      await shot('a3_day90_night', st(90, 60), 22);
      await shot('a4_day365_night', st(365, 140), 22);
      await shot('b1_day1_noon', st(0, 1), 13);
      await shot('b2_day90_noon', st(90, 60), 13);
      await shot('b3_day30_dawn', st(30, 24), 7);
      await shot('b4_day90_dusk', st(90, 60), 18.6);
      await shot(
        'c1_storm',
        st(30, 24),
        13,
        const Weather(storm: .5, lamp: .2),
      );
      await shot('c2_storm', st(30, 24), 22, const Weather(storm: 1, lamp: 1));
      await shot(
        'c3_part',
        st(30, 25),
        22,
        const Weather(storm: .6, lamp: 1, part: .5, lanternFall: .4),
      );
      await shot(
        'c0_storm',
        st(30, 24),
        13,
        const Weather(storm: .25, lamp: .6),
      );
      await shot(
        'c4_part',
        st(30, 25),
        13,
        const Weather(storm: .8, lamp: 1, part: .25, lanternFall: .1),
      );
      await shot(
        'd1_north',
        st(90, 60, coast: ShopItem.coastNorth, house: ShopItem.houseStriped),
        22,
      );
      await shot(
        'd2_south',
        st(90, 60, coast: ShopItem.coastSouth, house: ShopItem.houseStone),
        13,
      );
      await shot(
        'd3_winter',
        st(90, 60, coast: ShopItem.coastWinter, house: ShopItem.houseIron),
        13,
      );
      await save('z_animals', const Size(1200, 1200), (c) {
        c.drawRect(
          const Rect.fromLTWH(0, 0, 1200, 1200),
          Paint()..color = const Color(0xFF274657),
        );
        for (final r in Returned.values) {
          c
            ..save()
            ..translate(150 + (r.index % 4) * 300, 240 + (r.index ~/ 4) * 295)
            ..scale(2);
          drawReturned(c, r, 5.6, ReturnedInk.page);
          c.restore();
        }
      });
    });
  });

  testWidgets('gale', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    Widget cell(GaleMood m, ShopItem o) => Gale(mood: m, outfit: o, size: 290);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: Container(
            color: const Color(0xFF274657),
            child: Wrap(
              children: [
                for (final m in GaleMood.values) cell(m, ShopItem.outfitNone),
                cell(GaleMood.idle, ShopItem.outfitScarf),
                cell(GaleMood.idle, ShopItem.outfitRainHat),
              ],
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    await tester.runAsync(() async {
      final img =
          await (key.currentContext!.findRenderObject()! as dynamic).toImage()
              as ui.Image;
      final b = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$out/z_gale.png').writeAsBytesSync(b!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
  });
}
