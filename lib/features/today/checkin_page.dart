import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/draw.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../store/app_store.dart';

/// Two taps: how you feel, and how loud the craving is.
class CheckInPage extends StatefulWidget {
  const CheckInPage({super.key});
  @override
  State<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends State<CheckInPage> {
  int? _mood, _urge;
  bool _saved = false;

  Future<void> _save() async {
    if (_mood == null || _urge == null || _saved) return;
    setState(() => _saved = true);
    final store = context.read<AppStore>();
    await store.checkIn(CheckIn(at: store.now, mood: _mood!, urge: _urge!));
    if (!mounted) return;
    // Very low, or low three times in a row: care comes before everything.
    final low =
        _mood == 1 ||
        (store.checkIns.length >= 3 &&
            store.checkIns.take(3).every((c) => c.mood <= 2));
    if (low) {
      context.pushReplacement('/care');
      return;
    }
    feelDone();
    if (_urge! >= 3) return; // stays, and offers SOS
    showToast(context, tr('Thank you. That is noted.'));
    leave(context);
  }

  @override
  Widget build(BuildContext context) {
    final moods = [
      tr('Very low'),
      tr('Low'),
      tr('Okay'),
      tr('Good'),
      tr('Very good'),
    ];
    final urges = [
      tr('Quiet'),
      tr('A little'),
      tr('Medium'),
      tr('Strong'),
      tr('Very strong'),
    ];
    return SubPage(
      title: tr('How are you now?'),
      bottom: _saved && (_urge ?? 0) >= 3
          ? LampButton(
              tr('Ride this one out together'),
              onTap: () => context.pushReplacement('/sos'),
            )
          : LampButton(
              tr('That’s it'),
              onTap: _mood == null || _urge == null || _saved
                  ? null
                  : () => unawaited(_save()),
            ),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                child: Press(
                  label: moods[i - 1],
                  selected: _mood == i,
                  scale: .92,
                  onTap: _saved ? null : () => setState(() => _mood = i),
                  child: Column(
                    spacing: 8,
                    children: [
                      AnimatedScale(
                        scale: _mood == i ? 1.12 : 1,
                        duration: Motion.of(context, Motion.base),
                        curve: Motion.lively,
                        child: SeaFace(mood: i, on: _mood == i, size: 56),
                      ),
                      Text(
                        moods[i - 1],
                        textAlign: TextAlign.center,
                        style: Type.label.copyWith(
                          fontSize: 12,
                          color: _mood == i ? context.c.text : context.c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        Heading(tr('And the craving?')),
        for (var i = 0; i < 5; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Press(
              label: urges[i],
              selected: _urge == i,
              onTap: _saved ? null : () => setState(() => _urge = i),
              child: AnimatedContainer(
                duration: Motion.quick,
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                  color: _urge == i ? context.c.light : context.c.surface,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        urges[i],
                        style: Type.strong.copyWith(
                          color: _urge == i ? context.c.onLight : null,
                        ),
                      ),
                    ),
                    CustomPaint(
                      size: const Size(96, 30),
                      painter: _Swell(
                        i,
                        _urge == i ? context.c.onLight : context.c.storm,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        TextAction(
          tr('I need more than an app right now'),
          onTap: () => unawaited(context.push('/care')),
        ),
      ],
    );
  }
}

/// A line of sea, calmer or rougher.
class _Swell extends CustomPainter {
  _Swell(this.level, this.color);
  final int level;
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final p = Path();
    for (var x = 0.0; x <= s.width; x += 2) {
      final y =
          s.height / 2 +
          (1 + level * 2.9) * math.sin(x / s.width * math.pi * 6);
      x == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    c.drawPath(p, lineOf(color, 2.6));
  }

  @override
  bool shouldRepaint(_Swell old) => old.color != color;
}

/// Five faces in the sea's colours: the mouth is a wave.
class SeaFace extends StatelessWidget {
  const SeaFace({
    super.key,
    required this.mood,
    this.on = true,
    this.size = 40,
  });
  final int mood;
  final bool on;
  final double size;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: Motion.quick,
    builder: (_, v, _) => CustomPaint(
      size: Size.square(size),
      painter: _FacePainter(mood, v, context.c),
    ),
  );
}

class _FacePainter extends CustomPainter {
  _FacePainter(this.mood, this.on, this.c);
  final int mood;
  final double on;
  final Palette c;

  static const _tones = [
    Color(0xFF8FA6C4),
    Color(0xFF9DBBCB),
    Color(0xFFA9CFC6),
    Color(0xFFD9D493),
    Color(0xFFFFC55C),
  ];

  @override
  void paint(Canvas canvas, Size s) {
    canvas.scale(s.width / 56);
    const ink = Color(0xFF13222C);
    final face = mix(c.raised, _tones[mood - 1], .25 + .75 * on);
    final line = mix(c.muted, ink, on);
    canvas.drawCircle(const Offset(28, 28), 27, fillOf(face));
    final up = (mood - 3) * 4.6;
    canvas
      ..drawPath(
        Path()
          ..moveTo(17, 35 - up * .35)
          ..quadraticBezierTo(28, 36 + up, 39, 35 - up * .35),
        lineOf(line, 3),
      )
      ..drawCircle(const Offset(20, 23), 2.7, fillOf(line))
      ..drawCircle(const Offset(36, 23), 2.7, fillOf(line));
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.on != on || old.c != c || old.mood != mood;
}
