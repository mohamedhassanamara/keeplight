import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/draw.dart';
import '../../domain/game.dart';

/// A lighthouse standing on [foot]. Its lamp is 134 above the foot.
void drawLighthouse(
  Canvas c,
  Offset foot,
  ShopItem style,
  double night, {
  bool on = true,
}) {
  c
    ..save()
    ..translate(foot.dx, foot.dy);
  const shade = Color(0xFF0B1722);
  Color d(Color x) => mix(x, shade, .5 * night);
  final (wall, band, cap) = switch (style) {
    ShopItem.houseStriped => (
      d(const Color(0xFFF1EADB)),
      d(const Color(0xFFC9614A)),
      d(const Color(0xFF7E3A30)),
    ),
    ShopItem.houseStone => (
      d(const Color(0xFFA9A594)),
      d(const Color(0xFF858171)),
      d(const Color(0xFF3F4B50)),
    ),
    ShopItem.houseIron => (
      d(const Color(0xFF5E7A82)),
      d(const Color(0xFF46616A)),
      d(const Color(0xFF2B3F47)),
    ),
    _ => (
      d(const Color(0xFFEFE9DB)),
      d(const Color(0xFF4F7F8C)),
      d(const Color(0xFF2F4F5C)),
    ),
  };
  final tower = poly([-15, 2, -9.5, -112, 9.5, -112, 15, 2]);

  if (style == ShopItem.houseIron) {
    // An open iron frame around a slim core.
    c.drawRect(const Rect.fromLTRB(-3.6, -112, 3.6, 2), fillOf(wall));
    final bar = lineOf(band, 2);
    for (final s in const [-1.0, 1.0]) {
      c.drawLine(Offset(s * 17, 2), Offset(s * 8, -112), bar);
    }
    for (var i = 0; i < 5; i++) {
      final y = 2.0 - i * 22.8, y2 = y - 22.8;
      double half(double y) => 17 - 9 * (2 - y) / 114;
      c
        ..drawLine(Offset(-half(y2), y2), Offset(half(y2), y2), bar)
        ..drawLine(Offset(-half(y), y), Offset(half(y2), y2), lineOf(band, 1.1))
        ..drawLine(
          Offset(half(y), y),
          Offset(-half(y2), y2),
          lineOf(band, 1.1),
        );
    }
  } else {
    c
      ..drawPath(tower, fillOf(wall))
      ..save()
      ..clipPath(tower);
    switch (style) {
      case ShopItem.houseStriped:
        for (final y in const [-98.0, -62.0, -26.0]) {
          c.drawRect(Rect.fromLTWH(-20, y, 40, 18), fillOf(band));
        }
      case ShopItem.houseStone:
        for (var row = 0; row < 12; row++) {
          final y = -9.6 * row;
          c.drawLine(Offset(-20, y), Offset(20, y), lineOf(band, .9));
          for (var x = -18.0 + (row.isEven ? 0 : 5); x < 20; x += 10) {
            c.drawLine(Offset(x, y), Offset(x, y - 9.6), lineOf(band, .9));
          }
        }
      default:
        c.drawRect(const Rect.fromLTWH(-20, -74, 40, 24), fillOf(band));
    }
    // Shade on the side away from the sea.
    c
      ..drawRect(
        const Rect.fromLTRB(3.5, -120, 20, 4),
        fillOf(shade.withValues(alpha: .17)),
      )
      ..restore();
    for (final y in const [-92.0, -40.0]) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(-1, y), width: 4.4, height: 7),
          const Radius.circular(2.2),
        ),
        fillOf(mix(cap, const Color(0xFFFFD27A), on ? .35 + .6 * night : 0)),
      );
    }
    c.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTRB(-5, -15, 5, 2),
        topLeft: const Radius.circular(5),
        topRight: const Radius.circular(5),
      ),
      fillOf(cap),
    );
  }

  // Gallery, glass and cap.
  c
    ..drawRRect(
      RRect.fromLTRBR(-15, -117, 15, -112, const Radius.circular(1.6)),
      fillOf(cap),
    )
    ..drawLine(
      const Offset(-14, -123),
      const Offset(14, -123),
      lineOf(cap, 1.2),
    );
  for (final x in const [-14.0, -7.0, 7.0, 14.0]) {
    c.drawLine(Offset(x, -117), Offset(x, -123), lineOf(cap, 1.2));
  }
  const room = Rect.fromLTRB(-8, -143, 8, -117);
  c.drawRect(
    room,
    on
        ? (Paint()
            ..shader = ui.Gradient.linear(
              room.topCenter,
              room.bottomCenter,
              const [Color(0xFFFFE9B5), Color(0xFFFFB949)],
            ))
        : fillOf(d(const Color(0xFF6D8892))),
  );
  for (final x in const [-8.0, 0.0, 8.0]) {
    c.drawLine(Offset(x, -143), Offset(x, -117), lineOf(cap, 1.3));
  }
  c
    ..drawPath(
      Path()
        ..moveTo(-11.5, -142)
        ..quadraticBezierTo(-9, -155, 0, -157)
        ..quadraticBezierTo(9, -155, 11.5, -142)
        ..close(),
      fillOf(cap),
    )
    ..drawLine(const Offset(0, -157), const Offset(0, -164), lineOf(cap, 1.6))
    ..drawCircle(const Offset(0, -165), 1.8, fillOf(cap))
    ..restore();
}
