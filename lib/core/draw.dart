import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Small helpers shared by all art drawn in code.
Paint fillOf(Color c) => Paint()..color = c;

Paint lineOf(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = w;

Color mix(Color a, Color b, double t) => Color.lerp(a, b, t.clamp(0, 1))!;

double lerp(double a, double b, double t) => a + (b - a) * t;

/// 0 before [a], 1 after [b], smooth in between.
double ramp(double x, double a, double b) {
  final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// A steady pseudo-random number in 0..1 for index [i].
double noise(int i, [int seed = 0]) {
  final x = math.sin(i * 127.1 + seed * 311.7) * 43758.5453;
  return x - x.floorToDouble();
}

Path poly(List<double> xy, {bool close = true}) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length; i += 2) {
    p.lineTo(xy[i], xy[i + 1]);
  }
  if (close) p.close();
  return p;
}

/// A smooth curve through points given as x, y, x, y…
Path smooth(List<double> xy, {bool close = false}) {
  final p = Path()..moveTo(xy[0], xy[1]);
  for (var i = 2; i < xy.length - 2; i += 2) {
    p.quadraticBezierTo(
      xy[i],
      xy[i + 1],
      (xy[i] + xy[i + 2]) / 2,
      (xy[i + 1] + xy[i + 3]) / 2,
    );
  }
  p.lineTo(xy[xy.length - 2], xy[xy.length - 1]);
  if (close) p.close();
  return p;
}

/// One soft round light, drawn many times in a single call.
abstract final class GlowSprite {
  static const _size = 64;
  static ui.Image? _image;

  static ui.Image get image {
    if (_image != null) return _image!;
    final rec = ui.PictureRecorder();
    const c = Offset(_size / 2, _size / 2);
    Canvas(rec).drawCircle(
      c,
      _size / 2,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          _size / 2,
          const [Color(0xFFFFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
          const [0, .32, 1],
        ),
    );
    return _image = rec.endRecording().toImageSync(_size, _size);
  }
}

/// Collects glows and paints them with one draw call.
class Glows {
  final _at = <RSTransform>[];
  final _rects = <Rect>[];
  final _colors = <Color>[];
  static const _src = Rect.fromLTWH(0, 0, 64, 64);

  void add(Offset c, double radius, Color color) {
    final k = radius / 32;
    _at.add(RSTransform(k, 0, c.dx - radius, c.dy - radius));
    _rects.add(_src);
    _colors.add(color);
  }

  void paint(Canvas canvas, {BlendMode mode = BlendMode.srcOver}) {
    if (_at.isEmpty) return;
    canvas.drawAtlas(
      GlowSprite.image,
      _at,
      _rects,
      _colors,
      BlendMode.modulate,
      null,
      Paint()
        ..blendMode = mode
        ..filterQuality = FilterQuality.low,
    );
  }
}

/// Sparks for the big moments: a fixed pool, one draw call.
class Sparks {
  Sparks([this.capacity = 120]) : _d = Float32List(capacity * 7);
  final int capacity;
  final Float32List _d; // x, y, vx, vy, age, life, size
  final _colors = <int, Color>{};
  int _next = 0;
  final _random = math.Random();

  void burst(
    Offset at,
    int count,
    List<Color> colors, {
    double speed = 120,
    double up = 0,
    double life = 1.6,
    double size = 7,
  }) {
    for (var i = 0; i < count; i++) {
      final o = _next * 7;
      final a = _random.nextDouble() * math.pi * 2;
      final v = speed * (.3 + .7 * _random.nextDouble());
      _d[o] = at.dx;
      _d[o + 1] = at.dy;
      _d[o + 2] = math.cos(a) * v;
      _d[o + 3] = math.sin(a) * v - up;
      _d[o + 4] = 0;
      _d[o + 5] = life * (.5 + .5 * _random.nextDouble());
      _d[o + 6] = size * (.5 + .7 * _random.nextDouble());
      _colors[_next] = colors[_random.nextInt(colors.length)];
      _next = (_next + 1) % capacity;
    }
  }

  void step(double dt) {
    final keep = math.exp(-1.9 * dt);
    for (var i = 0; i < capacity; i++) {
      final o = i * 7;
      if (_d[o + 5] == 0) continue;
      _d[o + 4] += dt;
      if (_d[o + 4] >= _d[o + 5]) {
        _d[o + 5] = 0;
        continue;
      }
      _d[o + 2] *= keep;
      _d[o + 3] = _d[o + 3] * keep + 26 * dt;
      _d[o] += _d[o + 2] * dt;
      _d[o + 1] += _d[o + 3] * dt;
    }
  }

  void paint(Canvas canvas) {
    final g = Glows();
    for (var i = 0; i < capacity; i++) {
      final o = i * 7;
      if (_d[o + 5] == 0) continue;
      final k = 1 - _d[o + 4] / _d[o + 5];
      g.add(
        Offset(_d[o], _d[o + 1]),
        _d[o + 6] * (.4 + .6 * k),
        _colors[i]!.withValues(alpha: k),
      );
    }
    g.paint(canvas);
  }
}

/// Point pairs for [Canvas.drawRawPoints].
class Float32Points {
  Float32Points(int count) : data = Float32List(count * 2);
  final Float32List data;
  void set(int i, double x, double y) {
    data[i * 2] = x;
    data[i * 2 + 1] = y;
  }
}
