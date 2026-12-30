import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'content/labels.dart';
import 'core/icons.dart';
import 'core/l10n.dart';
import 'core/motion.dart';
import 'core/theme.dart';
import 'core/ui.dart';
import 'features/coast/coast.dart';
import 'store/app_store.dart';

/// The four main pages with the lamp in the middle: SOS is always one tap
/// away. Also shows what was reached, once the user is back here.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.shell, required this.children});
  final StatefulNavigationShell shell;
  final List<Widget> children;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  Timer? _wait;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = context.watch<AppStore>();
    final here = ModalRoute.isCurrentOf(context) ?? true;
    if (!here || store.moments.isEmpty || (_wait?.isActive ?? false)) return;
    _wait = Timer(const Duration(milliseconds: 700), _show);
  }

  void _show() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final store = context.read<AppStore>();
    if (store.moments.isEmpty) return;
    final m = store.moments.removeFirst();
    void small(String text, String action, String route) {
      showToast(
        context,
        text,
        action: action,
        onAction: () => unawaited(context.push(route)),
      );
      // The next one waits until this one is gone.
      _wait = Timer(const Duration(seconds: 7), _show);
    }

    switch (m) {
      case ReturnedMoment(:final returned):
        small(
          tr('{name}: back on your coast.', {'name': returned.label}),
          tr('See'),
          '/collection',
        );
      case StormMoment(:final storm):
        small(
          storm.trigger == null
              ? tr('This week’s storm has broken up.')
              : tr('This week’s {trigger} storm has broken up.', {
                  'trigger': storm.trigger!.label.toLowerCase(),
                }),
          tr('See'),
          '/keeper',
        );
      default:
        unawaited(context.push('/moment', extra: m));
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = widget.shell.currentIndex;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          for (final (i, w) in widget.children.indexed)
            _Branch(on: i == at, child: w),
        ],
      ),
      bottomNavigationBar: _Bar(
        at: at,
        onPick: (i) => widget.shell.goBranch(i, initialLocation: i == at),
      ),
    );
  }
}

/// Keeps each page alive and fades between them; a hidden one stands still.
class _Branch extends StatefulWidget {
  const _Branch({required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<_Branch> createState() => _BranchState();
}

class _BranchState extends State<_Branch> {
  late bool _gone = !widget.on;

  @override
  void didUpdateWidget(_Branch old) {
    super.didUpdateWidget(old);
    if (widget.on) _gone = false;
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: _gone,
    child: IgnorePointer(
      ignoring: !widget.on,
      child: AnimatedOpacity(
        opacity: widget.on ? 1 : 0,
        duration: Motion.fade(context, Motion.base),
        curve: Motion.change,
        onEnd: () => setState(() => _gone = !widget.on),
        child: TickerMode(
          enabled: widget.on,
          child: ColoredBox(color: context.c.ground, child: widget.child),
        ),
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.at, required this.onPick});
  final int at;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget tab(int i, IconData off, IconData on, String label) => Expanded(
      child: Press(
        label: label,
        selected: at == i,
        scale: .92,
        onTap: () => onPick(i),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 3,
            children: [
              AnimatedSwitcher(
                duration: Motion.quick,
                child: Icon(
                  at == i ? on : off,
                  key: ValueKey(at == i),
                  size: 25,
                  color: at == i ? c.text : c.muted,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
                style: Type.label.copyWith(
                  fontSize: 12,
                  color: at == i ? c.text : c.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return Container(
      color: c.ground,
      padding: EdgeInsets.fromLTRB(
        8,
        4,
        8,
        MediaQuery.paddingOf(context).bottom.clamp(6, 26),
      ),
      child: Row(
        children: [
          tab(0, Ic.today, Ic.todayOn, tr('Today')),
          tab(1, Ic.journey, Ic.journeyOn, tr('Journey')),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Press(
              label: tr('SOS'),
              hint: tr('Opens help for a craving'),
              scale: .9,
              onTap: () => unawaited(context.push('/sos')),
              child: Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.light,
                ),
                child: Icon(Ic.lighthouse, size: 34, color: c.onLight),
              ),
            ),
          ),
          tab(2, Ic.patterns, Ic.patternsOn, tr('Patterns')),
          tab(3, Ic.keeper, Ic.keeperOn, tr('Keeper')),
        ],
      ),
    );
  }
}

/// Shown for the moment the data needs to open. SOS already works.
class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final error = context.select<AppStore, Object?>((s) => s.error);
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: CoastView(state: CoastState())),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Gap.edge),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    if (error != null)
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            Text(
                              tr('Your data did not open'),
                              style: Type.heading,
                            ),
                            Text(
                              tr(
                                'Nothing was deleted. Try again, or restart your phone. SOS works in the meantime.',
                              ),
                              style: Type.body.copyWith(color: context.c.muted),
                            ),
                            SoftButton(
                              tr('Try again'),
                              onTap: () =>
                                  unawaited(context.read<AppStore>().boot()),
                            ),
                          ],
                        ),
                      ),
                    LampButton(
                      tr('I have a craving'),
                      icon: Ic.lighthouse,
                      onTap: () => unawaited(context.push('/sos')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
