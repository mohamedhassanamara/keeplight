// Renders Intercept's launcher icons from BrandMarkPainter.
//
//   flutter test tool/generate_icons_test.dart
//   ./tool/strip_ios_icon_alpha.sh   # App Store rejects alpha channels
//
// Lives in tool/ (not test/) so a normal `flutter test` does not rewrite assets.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:intercept/widgets/brand_mark.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _render(String path, int px, BrandMarkPainter painter) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  painter.paint(canvas, Size.square(px.toDouble()));
  final image = await recorder.endRecording().toImage(px, px);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('generate icons', (tester) async {
    await tester.runAsync(() async {
      // iOS: full-bleed square, the OS applies the mask.
      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      const iosSizes = {
        'Icon-App-20x20@1x.png': 20,
        'Icon-App-20x20@2x.png': 40,
        'Icon-App-20x20@3x.png': 60,
        'Icon-App-29x29@1x.png': 29,
        'Icon-App-29x29@2x.png': 58,
        'Icon-App-29x29@3x.png': 87,
        'Icon-App-40x40@1x.png': 40,
        'Icon-App-40x40@2x.png': 80,
        'Icon-App-40x40@3x.png': 120,
        'Icon-App-60x60@2x.png': 120,
        'Icon-App-60x60@3x.png': 180,
        'Icon-App-76x76@1x.png': 76,
        'Icon-App-76x76@2x.png': 152,
        'Icon-App-83.5x83.5@2x.png': 167,
        'Icon-App-1024x1024@1x.png': 1024,
      };
      for (final e in iosSizes.entries) {
        await _render('$ios/${e.key}', e.value, const BrandMarkPainter());
      }

      // Android: legacy rounded icon + adaptive foreground (108dp canvas, 66dp safe zone).
      const res = 'android/app/src/main/res';
      const densities = {
        'mdpi': 1.0,
        'hdpi': 1.5,
        'xhdpi': 2.0,
        'xxhdpi': 3.0,
        'xxxhdpi': 4.0,
      };
      for (final d in densities.entries) {
        await _render(
          '$res/mipmap-${d.key}/ic_launcher.png',
          (48 * d.value).round(),
          const BrandMarkPainter(background: BrandBackground.rounded),
        );
        await _render(
          '$res/mipmap-${d.key}/ic_launcher_round.png',
          (48 * d.value).round(),
          const BrandMarkPainter(background: BrandBackground.circle),
        );
        await _render(
          '$res/mipmap-${d.key}/ic_launcher_foreground.png',
          (108 * d.value).round(),
          const BrandMarkPainter(
            background: BrandBackground.none,
            markScale: 0.8,
          ),
        );
      }

      // Website + README.
      await _render(
        'website/assets/icon-512.png',
        512,
        const BrandMarkPainter(background: BrandBackground.rounded),
      );
      await _render(
        'website/assets/icon-192.png',
        192,
        const BrandMarkPainter(background: BrandBackground.rounded),
      );
      await _render(
        'website/assets/apple-touch-icon.png',
        180,
        const BrandMarkPainter(),
      );
      await _render(
        'website/assets/favicon-32.png',
        32,
        const BrandMarkPainter(background: BrandBackground.rounded),
      );
    });
  });
}
