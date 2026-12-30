import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'feel.dart';

/// How Keeplight moves. The rules are in docs/next/DESIGN.md.
abstract final class Motion {
  static const quick = Duration(milliseconds: 160);
  static const base = Duration(milliseconds: 340);
  static const slow = Duration(milliseconds: 700);
  static const scene = Duration(milliseconds: 1600);
  static const stagger = Duration(milliseconds: 50);

  static const enter = Curves.easeOutCubic;
  static const leave = Curves.easeInCubic;
  static const change = Cubic(.4, 0, .1, 1);

  /// Cards and panels: arrives without a visible bounce.
  static const settle = SpringCurve(stiffness: 170, damping: 24);

  /// Rewards: goes past and comes back.
  static const lively = SpringCurve(stiffness: 220, damping: 13);

  /// iOS Low Power Mode, kept up to date by [Feel].
  static final lowPower = ValueNotifier(false);

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// For movement: nothing when motion is reduced.
  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// For fades, which stay in Reduce Motion.
  static Duration fade(BuildContext context, Duration d) =>
      reduced(context) ? quick : d;
}

/// A damped spring as a curve, so implicit animations can use it.
class SpringCurve extends Curve {
  const SpringCurve({required this.stiffness, required this.damping});
  final double stiffness;
  final double damping;

  @override
  double transformInternal(double t) {
    final sim = SpringSimulation(
      SpringDescription(mass: 1, stiffness: stiffness, damping: damping),
      0,
      1,
      0,
    );
    final settled = 12 / damping;
    return sim.x(t * settled) + (1 - sim.x(settled)) * t;
  }
}

/// Fades and rises into place; [index] staggers a list.
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.index = 0, this.dy = 16});
  final Widget child;
  final int index;
  final double dy;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this);
  Animation<double>? _a;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_a != null) return;
    final wait = Motion.stagger * widget.index.clamp(0, 8);
    final d = Motion.fade(context, Motion.slow) + wait;
    _c.duration = d;
    _a = CurvedAnimation(
      parent: _c,
      curve: Interval(
        wait.inMilliseconds / d.inMilliseconds,
        1,
        curve: Motion.enter,
      ),
    );
    unawaited(_c.forward());
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dy = Motion.reduced(context) ? 0.0 : widget.dy;
    return AnimatedBuilder(
      animation: _a!,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: _a!.value,
        child: Transform.translate(
          offset: Offset(0, dy * (1 - _a!.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Presses in at once and springs back.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.label,
    this.hint,
    this.selected,
    this.scale = .965,
    this.haptic = true,
  });
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Spoken instead of the content.
  final String? label;
  final String? hint;
  final bool? selected;
  final double scale;
  final bool haptic;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _down = false;
  void _set(bool v) => setState(() => _down = v);

  @override
  Widget build(BuildContext context) {
    final tap = widget.onTap == null
        ? null
        : () {
            if (widget.haptic) Feel.tap();
            widget.onTap!();
          };
    return Semantics(
      container: true,
      button: true,
      enabled: tap != null,
      selected: widget.selected,
      label: widget.label,
      hint: widget.hint,
      onTap: tap,
      onLongPress: widget.onLongPress,
      excludeSemantics: widget.label != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: tap == null ? null : (_) => _set(true),
        onTapUp: tap == null ? null : (_) => _set(false),
        onTapCancel: tap == null ? null : () => _set(false),
        onTap: tap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _down && !Motion.reduced(context) ? widget.scale : 1,
          duration: _down ? const Duration(milliseconds: 70) : Motion.base,
          curve: _down ? Curves.easeOut : Motion.lively,
          child: AnimatedOpacity(
            opacity: _down ? .82 : 1,
            duration: Motion.quick,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Swaps its child with a fade while its size follows.
class Swap extends StatelessWidget {
  const Swap({
    super.key,
    required this.child,
    this.alignment = Alignment.topCenter,
    this.resize = true,
  });
  final Widget child;
  final Alignment alignment;
  final bool resize;

  @override
  Widget build(BuildContext context) {
    final fade = AnimatedSwitcher(
      duration: Motion.fade(context, Motion.base),
      switchInCurve: const Interval(.25, 1, curve: Motion.enter),
      switchOutCurve: const Interval(.4, 1, curve: Motion.leave),
      layoutBuilder: (now, old) =>
          Stack(alignment: alignment, children: [...old, ?now]),
      child: child,
    );
    if (!resize || Motion.reduced(context)) return fade;
    return AnimatedSize(
      duration: Motion.base,
      curve: Motion.change,
      alignment: alignment,
      clipBehavior: Clip.none,
      child: fade,
    );
  }
}

/// Counts from the value shown before to the new one.
class CountTo extends StatelessWidget {
  const CountTo(
    this.value, {
    super.key,
    required this.format,
    this.style,
    this.from,
    this.duration = const Duration(milliseconds: 1000),
  });
  final double value;

  /// Where the very first count starts. Without it, it is simply there.
  final double? from;
  final String Function(double) format;
  final TextStyle? style;
  final Duration duration;

  @override
  Widget build(BuildContext context) => Semantics(
    label: format(value),
    excludeSemantics: true,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: from ?? value, end: value),
      duration: Motion.of(context, duration),
      curve: Motion.enter,
      builder: (_, v, _) => Text(format(v), style: style),
    ),
  );
}

/// A value that glides from old to new.
class Glide extends StatelessWidget {
  const Glide({
    super.key,
    required this.value,
    required this.builder,
    this.from,
    this.duration = Motion.slow,
    this.curve = Motion.change,
    this.child,
  });
  final double value;
  final double? from;
  final Duration duration;
  final Curve curve;
  final Widget? child;
  final Widget Function(BuildContext, double, Widget?) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: from ?? value, end: value),
    duration: Motion.of(context, duration),
    curve: curve,
    builder: builder,
    child: child,
  );
}

/// Seconds for looping art. Stops when hidden (TickerMode), halves its rate in
/// Low Power Mode, and stands still with Reduce Motion.
class SceneClock extends ChangeNotifier {
  SceneClock(TickerProvider vsync, {this.at = 3}) : time = at {
    _ticker = vsync.createTicker(_tick);
  }

  /// The moment shown when nothing moves.
  final double at;
  double time;
  double dt = 0;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _debt = 0;

  void run(bool on) {
    if (on == _ticker.isActive) return;
    if (on) {
      _last = Duration.zero;
      unawaited(_ticker.start());
    } else {
      _ticker.stop();
    }
  }

  void _tick(Duration now) {
    // A frame after a pause must not jump.
    final step = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    _debt += step;
    if (Motion.lowPower.value && _debt < 1 / 24) return;
    dt = _debt;
    _debt = 0;
    time += dt;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Platform page transitions; a plain fade with Reduce Motion.
class CalmTransitions extends PageTransitionsBuilder {
  const CalmTransitions(this.inner);
  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Motion.reduced(context)
      ? FadeTransition(opacity: animation, child: child)
      : inner.buildTransitions<T>(
          route,
          context,
          animation,
          secondaryAnimation,
          child,
        );
}

/// Where the finger went down last, so a page can open from what was touched.
abstract final class LastTouch {
  static Offset? at;
}

/// Opens a full-screen page as a circle of light from the touched point.
class LightReveal extends StatelessWidget {
  const LightReveal({super.key, required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Motion.reduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    final a = CurvedAnimation(
      parent: animation,
      curve: Motion.change,
      reverseCurve: Curves.easeInCubic,
    );
    final size = MediaQuery.sizeOf(context);
    final from = LastTouch.at ?? Offset(size.width / 2, size.height - 60);
    return AnimatedBuilder(
      animation: a,
      child: child,
      builder: (_, child) => a.value >= 1
          ? child!
          : ClipPath(clipper: _Circle(from, a.value), child: child),
    );
  }
}

class _Circle extends CustomClipper<Path> {
  _Circle(this.from, this.t);
  final Offset from;
  final double t;

  @override
  Path getClip(Size size) {
    final far = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map((o) => (o - from).distance).reduce(math.max);
    return Path()
      ..addOval(Rect.fromCircle(center: from, radius: 28 + (far - 28) * t));
  }

  @override
  bool shouldReclip(_Circle old) => old.t != t;
}
