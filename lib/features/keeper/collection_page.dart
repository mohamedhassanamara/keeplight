import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../store/app_store.dart';
import '../coast/returned.dart';

/// Who and what came back to the coast.
class CollectionPage extends StatelessWidget {
  const CollectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final have = store.returned;
    final counts = store.counts;
    final list = [
      ...Returned.values.where(have.contains),
      ...Returned.values.where((r) => !have.contains(r)),
    ];
    return SubPage(
      title: tr('Back on the coast'),
      children: [
        LayoutBuilder(
          builder: (context, box) {
            const gap = 14.0;
            final w = (box.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: 22,
              children: [
                for (final r in list)
                  SizedBox(
                    width: w,
                    child: Press(
                      label:
                          '${r.label}. ${have.contains(r) ? tr('Back') : r.needText}',
                      onTap: () => unawaited(
                        _open(context, r, have.contains(r), counts),
                      ),
                      child: Column(
                        spacing: 8,
                        children: [
                          ReturnedArt(r, width: w, known: have.contains(r)),
                          Text(
                            r.label,
                            textAlign: TextAlign.center,
                            style: Type.strong.copyWith(
                              color: have.contains(r) ? null : context.c.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _open(
    BuildContext context,
    Returned r,
    bool here,
    CoastCounts counts,
  ) => showPanel<void>(
    context,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Center(child: ReturnedArt(r, width: 260, known: here)),
        Text(r.label, style: Type.title, textAlign: TextAlign.center),
        Text(
          here ? tr('Back, and here to stay.') : r.needText,
          textAlign: TextAlign.center,
          style: Type.body.copyWith(color: context.c.muted),
        ),
        if (!here) Meter(value: counts.of(r.need) / r.amount),
      ],
    ),
  );
}

class ReturnedArt extends StatefulWidget {
  const ReturnedArt(
    this.returned, {
    super.key,
    this.width = 150,
    this.known = true,
  });
  final Returned returned;
  final double width;
  final bool known;
  @override
  State<ReturnedArt> createState() => _ReturnedArtState();
}

class _ReturnedArtState extends State<ReturnedArt>
    with SingleTickerProviderStateMixin {
  late final _clock = SceneClock(this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _clock.run(
      widget.known &&
          !Motion.reduced(context) &&
          TickerMode.valuesOf(context).enabled,
    );
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final sea = returnedPlaces[widget.returned]!.sea;
    return ExcludeSemantics(
      child: Container(
        width: widget.width,
        height: widget.width * .8,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: !widget.known
              ? c.surface
              : sea
              ? (c.dark ? const Color(0xFF1B4658) : const Color(0xFFB9DCE2))
              : (c.dark ? const Color(0xFF26473F) : const Color(0xFFD3E4CB)),
          borderRadius: BorderRadius.circular(Corner.card),
        ),
        child: CustomPaint(
          painter: _ArtPainter(
            _clock,
            widget.returned,
            widget.known ? null : c.raised,
          ),
        ),
      ),
    );
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.clock, this.r, this.shape) : super(repaint: clock);
  final SceneClock clock;
  final Returned r;

  /// Drawn as one flat shape while it is still away.
  final Color? shape;

  @override
  void paint(Canvas c, Size s) {
    if (shape != null) {
      c.saveLayer(
        Offset.zero & s,
        Paint()..colorFilter = ColorFilter.mode(shape!, BlendMode.srcIn),
      );
    }
    final k = s.width / 160;
    c
      ..save()
      ..translate(s.width / 2, s.height * .8)
      ..scale(k);
    drawReturned(c, r, clock.time, ReturnedInk.page);
    c.restore();
    if (shape != null) c.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.r != r || old.shape != shape;
}
