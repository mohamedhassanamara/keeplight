import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:keeplight/core/draw.dart';

/// Draws every app icon from one drawing.  flutter test tool/look/icon_test.dart
/// Then: python3 tool/flatten.py (the App Store refuses an alpha channel).
enum Look { full, dark, tinted, front, mono }

void icon(Canvas c, double size, Look look) {
  c.scale(size / 100);
  final bare = look == Look.dark || look == Look.front || look == Look.mono;
  final grey = look == Look.tinted || look == Look.mono;
  Color k(int argb, int g) => Color(grey ? g : argb);
  const all = Rect.fromLTWH(0, 0, 100, 100);
  if (!bare) {
    c.drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(50, 0),
          const Offset(50, 100),
          [k(0xFF0D2B3F, 0xFF141414), k(0xFF2B6676, 0xFF2A2A2A)],
        ),
    );
  }
  if (look == Look.front || look == Look.mono) {
    // Android shows the middle two thirds.
    c
      ..translate(50, 50)
      ..scale(.7)
      ..translate(-50, -50);
  }
  // The beam: wide, so it still reads at 20 pixels.
  const lamp = Offset(50, 31);
  if (look != Look.mono) {
    for (final (dir, a) in const [(-1.0, 1.0), (1.0, .5)]) {
      c.drawPath(
        poly([50, 31, 50 + dir * 64, 31 - 25, 50 + dir * 64, 31 + 13]),
        Paint()
          ..shader = ui.Gradient.linear(lamp, Offset(50 + dir * 56, 31), [
            k(0xFFFFD277, 0xFFE8E8E8).withValues(alpha: a),
            k(0xFFFFD277, 0xFFE8E8E8).withValues(alpha: 0),
          ]),
      );
    }
    c.drawCircle(
      lamp,
      30,
      Paint()
        ..shader = ui.Gradient.radial(lamp, 30, [
          k(0xFFFFC55C, 0xFFFFFFFF).withValues(alpha: .75),
          k(0xFFFFC55C, 0xFFFFFFFF).withValues(alpha: 0),
        ]),
    );
  }
  final wall = k(0xFFFBF3E2, 0xFFFFFFFF);
  final band = k(0xFFE0674A, 0xFF8A8A8A);
  final cap = k(0xFFE0674A, 0xFFB5B5B5);
  if (look == Look.mono) c.saveLayer(all, Paint());
  // Tower.
  double w(double y) => lerp(9.5, 15, (y - 40) / 46);
  Path part(double a, double b) =>
      poly([50 - w(a), a, 50 + w(a), a, 50 + w(b), b, 50 - w(b), b]);
  c
    ..drawPath(part(41, 88), fillOf(wall))
    ..drawPath(
      part(54, 67),
      look == Look.mono ? (Paint()..blendMode = BlendMode.clear) : fillOf(band),
    )
    ..drawRRect(
      RRect.fromLTRBR(36.5, 37.5, 63.5, 42.5, const Radius.circular(1.6)),
      fillOf(cap),
    )
    ..drawRRect(
      RRect.fromLTRBR(42, 24, 58, 38, const Radius.circular(1.5)),
      fillOf(k(0xFFFFE6A8, 0xFFFFFFFF)),
    )
    ..drawPath(
      Path()
        ..moveTo(38.5, 25.5)
        ..quadraticBezierTo(41, 13.5, 50, 12.5)
        ..quadraticBezierTo(59, 13.5, 61.5, 25.5)
        ..close(),
      fillOf(cap),
    );
  if (look == Look.mono) c.restore();
  if (look != Look.mono) {
    for (final (i, color) in [
      k(0xFF5FB0AE, 0xFF7A7A7A),
      k(0xFF2F8089, 0xFF4E4E4E),
    ].indexed) {
      final y = 80.0 + i * 8;
      final p = Path()..moveTo(-60, 160);
      for (var x = -60.0; x <= 160; x += 2) {
        p.lineTo(x, y + 2.6 * math.sin(x * .125 + i * 2.4));
      }
      c.drawPath(p..lineTo(160, 160), fillOf(color));
    }
  }
}

Future<void> save(String path, int px, Look look, [double round = 0]) async {
  final r = ui.PictureRecorder();
  final c = Canvas(r);
  final box = Rect.fromLTWH(0, 0, px.toDouble(), px.toDouble());
  c.clipRRect(RRect.fromRectAndRadius(box, Radius.circular(px * round)));
  icon(c, px.toDouble(), look);
  final image = await r.endRecording().toImage(px, px);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  testWidgets('icons', (tester) async {
    await tester.runAsync(() async {
      const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
      await save('$ios/icon.png', 1024, Look.full);
      await save('$ios/icon-dark.png', 1024, Look.dark);
      await save('$ios/icon-tinted.png', 1024, Look.tinted);
      const res = 'android/app/src/main/res';
      for (final (d, k) in const [
        ('mdpi', 1.0),
        ('hdpi', 1.5),
        ('xhdpi', 2.0),
        ('xxhdpi', 3.0),
        ('xxxhdpi', 4.0),
      ]) {
        final m = '$res/mipmap-$d';
        await save('$m/ic_launcher.png', (48 * k).round(), Look.full, .2);
        await save('$m/ic_launcher_round.png', (48 * k).round(), Look.full, .5);
        await save(
          '$m/ic_launcher_foreground.png',
          (108 * k).round(),
          Look.front,
        );
        await save('$m/ic_launcher_mono.png', (108 * k).round(), Look.mono);
      }
      const web = 'website/assets';
      await save('$web/icon-512.png', 512, Look.full, .22);
      await save('$web/icon-192.png', 192, Look.full, .22);
      await save('$web/apple-touch-icon.png', 180, Look.full);
      await save('$web/favicon-32.png', 32, Look.full, .22);
    });
  });
}
