import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Every colour of the interface, for one brightness. The coast has its own
/// colours in features/coast.
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.ground,
    required this.surface,
    required this.raised,
    required this.line,
    required this.text,
    required this.muted,
    required this.light,
    required this.onLight,
    required this.lightText,
    required this.sea,
    required this.onSea,
    required this.storm,
    required this.coral,
    required this.dark,
  });

  final Color ground, surface, raised, line, text, muted;

  /// The lamp: the main action, progress and SOS.
  final Color light, onLight;

  /// [light] made readable as text.
  final Color lightText;

  /// Calm, done.
  final Color sea, onSea;

  /// A craving.
  final Color storm;

  /// A slip, or a warning. Never red.
  final Color coral;
  final bool dark;

  static const night = Palette(
    ground: Color(0xFF0B1722),
    surface: Color(0xFF142431),
    raised: Color(0xFF1D3140),
    line: Color(0xFF294152),
    text: Color(0xFFF3EFE4),
    muted: Color(0xFF9FB4C0),
    light: Color(0xFFFFC55C),
    onLight: Color(0xFF2A1B00),
    lightText: Color(0xFFFFC55C),
    sea: Color(0xFF7FD1C2),
    onSea: Color(0xFF06231F),
    storm: Color(0xFF8FA6C4),
    coral: Color(0xFFF2A08C),
    dark: true,
  );

  static const day = Palette(
    ground: Color(0xFFE9F0F2),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFDCE7EA),
    line: Color(0xFFC6D5DA),
    text: Color(0xFF10222E),
    muted: Color(0xFF4A6270),
    light: Color(0xFFFFBE4D),
    onLight: Color(0xFF2A1B00),
    lightText: Color(0xFF875000),
    sea: Color(0xFF0C6B60),
    onSea: Color(0xFFFFFFFF),
    storm: Color(0xFF46618A),
    coral: Color(0xFFA1402A),
    dark: false,
  );

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return Palette(
      ground: c(ground, other.ground),
      surface: c(surface, other.surface),
      raised: c(raised, other.raised),
      line: c(line, other.line),
      text: c(text, other.text),
      muted: c(muted, other.muted),
      light: c(light, other.light),
      onLight: c(onLight, other.onLight),
      lightText: c(lightText, other.lightText),
      sea: c(sea, other.sea),
      onSea: c(onSea, other.onSea),
      storm: c(storm, other.storm),
      coral: c(coral, other.coral),
      dark: t < .5 ? dark : other.dark,
    );
  }
}

/// The type scale. One family; size and weight do the work.
abstract final class Type {
  static const family = 'ReadexPro';
  static const _figures = [FontFeature.tabularFigures()];

  static const huge = TextStyle(
    fontSize: 72,
    fontWeight: FontWeight.w300,
    height: 1.05,
    letterSpacing: -2.5,
    fontFeatures: _figures,
  );
  static const number = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w400,
    height: 1.15,
    letterSpacing: -.8,
    fontFeatures: _figures,
  );
  static const title = TextStyle(
    fontSize: 30,
    fontWeight: FontWeight.w500,
    height: 1.2,
    letterSpacing: -.7,
  );
  static const heading = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: -.3,
  );
  static const strong = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.4,
    letterSpacing: -.1,
  );
  static const body = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: -.1,
  );
  static const small = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
  );
  static const label = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.35,
    fontFeatures: _figures,
  );
}

abstract final class Gap {
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 36;

  /// Distance from the edge of the screen.
  static const double edge = 24;
}

abstract final class Corner {
  static const double small = 12;
  static const double card = 20;
  static const double sheet = 28;
}

extension ThemeX on BuildContext {
  Palette get c => Theme.of(this).extension<Palette>()!;
}

ThemeData buildTheme(Palette p) {
  final base = ThemeData(
    brightness: p.dark ? Brightness.dark : Brightness.light,
    fontFamily: Type.family,
    scaffoldBackgroundColor: p.ground,
    canvasColor: p.ground,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    colorScheme: ColorScheme(
      brightness: p.dark ? Brightness.dark : Brightness.light,
      primary: p.light,
      onPrimary: p.onLight,
      secondary: p.sea,
      onSecondary: p.onSea,
      error: p.coral,
      onError: p.ground,
      surface: p.surface,
      onSurface: p.text,
      outline: p.line,
    ),
  );
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Corner.small),
    borderSide: BorderSide(color: c, width: w),
  );
  return base.copyWith(
    extensions: [p],
    textTheme: base.textTheme.apply(
      fontFamily: Type.family,
      bodyColor: p.text,
      displayColor: p.text,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.lightText,
      selectionColor: p.light.withValues(alpha: .35),
      selectionHandleColor: p.lightText,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: CalmTransitions(CupertinoPageTransitionsBuilder()),
        TargetPlatform.android: CalmTransitions(
          FadeForwardsPageTransitionsBuilder(),
        ),
      },
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.raised,
      hintStyle: Type.body.copyWith(color: p.muted),
      contentPadding: const EdgeInsets.all(Gap.l),
      border: border(Colors.transparent, 0),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(p.lightText, 2),
    ),
  );
}
