import 'dart:ui';

import '../../core/draw.dart';
import '../../domain/game.dart';

/// The colours of the coast at one moment.
class SkyInk {
  const SkyInk({
    required this.top,
    required this.mid,
    required this.low,
    required this.sea,
    required this.deep,
    required this.land,
    required this.far,
    required this.smog,
    required this.cloud,
    required this.night,
  });
  final Color top, mid, low, sea, deep, land, far, smog, cloud;

  /// 1 at night, 0 by day: how much lamps and stars show.
  final double night;

  static SkyInk lerp(SkyInk a, SkyInk b, double t) => SkyInk(
    top: mix(a.top, b.top, t),
    mid: mix(a.mid, b.mid, t),
    low: mix(a.low, b.low, t),
    sea: mix(a.sea, b.sea, t),
    deep: mix(a.deep, b.deep, t),
    land: mix(a.land, b.land, t),
    far: mix(a.far, b.far, t),
    smog: mix(a.smog, b.smog, t),
    cloud: mix(a.cloud, b.cloud, t),
    night: a.night + (b.night - a.night) * t,
  );

  static const _night = SkyInk(
    top: Color(0xFF071421),
    mid: Color(0xFF10293C),
    low: Color(0xFF28495A),
    sea: Color(0xFF1B3D4E),
    deep: Color(0xFF0A1C29),
    land: Color(0xFF122B33),
    far: Color(0xFF1A3645),
    smog: Color(0xFF4B5358),
    cloud: Color(0xFF1C2E3D),
    night: 1,
  );
  static const _dawn = SkyInk(
    top: Color(0xFF27496A),
    mid: Color(0xFF7D86A0),
    low: Color(0xFFF1B48E),
    sea: Color(0xFF6E8797),
    deep: Color(0xFF274657),
    land: Color(0xFF2C4A4C),
    far: Color(0xFF6B7A8A),
    smog: Color(0xFF8E8784),
    cloud: Color(0xFF5B6880),
    night: .45,
  );
  static const _day = SkyInk(
    top: Color(0xFF2C6E92),
    mid: Color(0xFF63A3B8),
    low: Color(0xFFBFDDD9),
    sea: Color(0xFF3F8C9A),
    deep: Color(0xFF1B5568),
    land: Color(0xFF3F6D55),
    far: Color(0xFF7DA9AE),
    smog: Color(0xFFA0A49D),
    cloud: Color(0xFF6E8797),
    night: 0,
  );
  static const _dusk = SkyInk(
    top: Color(0xFF1F3458),
    mid: Color(0xFF6C5A78),
    low: Color(0xFFF0966B),
    sea: Color(0xFF64647E),
    deep: Color(0xFF1C2F47),
    land: Color(0xFF223B42),
    far: Color(0xFF574F68),
    smog: Color(0xFF7D726F),
    cloud: Color(0xFF454861),
    night: .6,
  );

  static const _hours = [
    (0.0, _night),
    (5.2, _night),
    (6.8, _dawn),
    (9.0, _day),
    (16.0, _day),
    (18.6, _dusk),
    (20.6, _night),
    (24.0, _night),
  ];

  /// The sky at [hour], with fractions.
  static SkyInk at(double hour, ShopItem coast) {
    final h = hour % 24;
    var i = 0;
    while (_hours[i + 1].$1 < h) {
      i++;
    }
    final (h0, a) = _hours[i];
    final (h1, b) = _hours[i + 1];
    return lerp(a, b, ramp(h, h0, h1))._dressed(coast);
  }

  SkyInk _dressed(ShopItem coast) => switch (coast) {
    ShopItem.coastNorth => _tint(
      sky: const Color(0xFF0E4A55),
      ground: const Color(0xFF23434F),
      amount: .3,
    ),
    ShopItem.coastSouth => _tint(
      sky: const Color(0xFFD98A62),
      ground: const Color(0xFF8A5744),
      amount: .3,
      groundAmount: .62,
    ),
    ShopItem.coastWinter => _tint(
      sky: const Color(0xFFB4CBDD),
      ground: const Color(0xFFD5E2EA),
      amount: .22,
      groundAmount: .55 + .15 * (1 - night),
    ),
    _ => this,
  };

  SkyInk _tint({
    required Color sky,
    required Color ground,
    required double amount,
    double? groundAmount,
  }) => SkyInk(
    top: mix(top, sky, amount * .3),
    mid: mix(mid, sky, amount * .7),
    low: mix(low, sky, amount),
    sea: mix(sea, sky, amount * .6),
    deep: mix(deep, sky, amount * .25),
    land: mix(land, ground, groundAmount ?? amount * 1.6),
    far: mix(far, ground, (groundAmount ?? amount) * .6),
    smog: smog,
    cloud: cloud,
    night: night,
  );
}
