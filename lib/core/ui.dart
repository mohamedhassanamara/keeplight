import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'feel.dart';
import 'icons.dart';
import 'l10n.dart';
import 'motion.dart';
import 'theme.dart';

/// The one main action of a screen.
class LampButton extends StatelessWidget {
  const LampButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.wide = true,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool wide;

  @override
  Widget build(BuildContext context) =>
      _Pill(label, onTap, icon, wide, context.c.light, context.c.onLight);
}

/// Every other action.
class SoftButton extends StatelessWidget {
  const SoftButton(
    this.label, {
    super.key,
    required this.onTap,
    this.icon,
    this.wide = true,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool wide;

  @override
  Widget build(BuildContext context) =>
      _Pill(label, onTap, icon, wide, context.c.raised, context.c.text);
}

class _Pill extends StatelessWidget {
  const _Pill(
    this.label,
    this.onTap,
    this.icon,
    this.wide,
    this.fill,
    this.ink,
  );
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool wide;
  final Color fill, ink;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: Motion.base,
    opacity: onTap == null ? .4 : 1,
    child: Press(
      onTap: onTap,
      label: label,
      child: Container(
        constraints: BoxConstraints(
          minHeight: 56,
          minWidth: wide ? double.infinity : 0,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            if (icon != null) Icon(icon, size: 22, color: ink),
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Type.strong.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A quiet text action.
class TextAction extends StatelessWidget {
  const TextAction(this.label, {super.key, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: Type.strong.copyWith(color: color ?? context.c.muted),
      ),
    ),
  );
}

/// A round icon button, 48 wide.
class IconTap extends StatelessWidget {
  const IconTap(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.filled = false,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool filled;
  final Color? color;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    scale: .88,
    child: Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? context.c.surface : Colors.transparent,
      ),
      child: Icon(icon, size: 24, color: color ?? context.c.text),
    ),
  );
}

/// A surface that groups what belongs together.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.label,
    this.color,
    this.padding = const EdgeInsets.all(20),
  });
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final Color? color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final box = AnimatedContainer(
      duration: Motion.base,
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.c.surface,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: child,
    );
    return onTap == null ? box : Press(onTap: onTap, label: label, child: box);
  }
}

/// A line that leads somewhere: icon, title, and where it stands.
class NavRow extends StatelessWidget {
  const NavRow({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.sub,
    this.leading,
    this.trailing,
    this.done = false,
  });
  final String title;
  final String? sub;
  final IconData? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        spacing: 16,
        children: [
          ?leading,
          if (icon != null) Icon(icon, size: 24, color: c.muted),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Type.strong),
                if (sub != null)
                  Text(sub!, style: Type.small.copyWith(color: c.muted)),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (done)
            Icon(Ic.check, size: 22, color: c.sea)
          else if (onTap != null)
            Icon(Ic.forward, size: 18, color: c.muted),
        ],
      ),
    );
    return onTap == null
        ? MergeSemantics(child: row)
        : Press(onTap: onTap, scale: .985, child: row);
  }
}

class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.sub,
    this.icon,
  });
  final String title;
  final String? sub;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    child: NavRow(
      title: title,
      sub: sub,
      icon: icon,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: _Knob(value),
    ),
  );
}

class _Knob extends StatelessWidget {
  const _Knob(this.on);
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Motion.of(context, Motion.base),
    curve: Motion.change,
    width: 50,
    height: 30,
    padding: const EdgeInsets.all(3),
    alignment: on
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      color: on ? context.c.sea : context.c.line,
      borderRadius: BorderRadius.circular(15),
    ),
    child: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? context.c.onSea : context.c.ground,
      ),
      child: on ? Icon(Ic.check, size: 14, color: context.c.sea) : null,
    ),
  );
}

class HairLine extends StatelessWidget {
  const HairLine({super.key});
  @override
  Widget build(BuildContext context) =>
      Container(height: 1, color: context.c.line.withValues(alpha: .6));
}

/// Rows with fine lines between them, on one surface.
class Rows extends StatelessWidget {
  const Rows(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    child: Column(
      children: [
        for (final (i, w) in children.indexed) ...[
          if (i > 0) const HairLine(),
          w,
        ],
      ],
    ),
  );
}

/// One of a few, picked with one tap.
class Choices<T> extends StatelessWidget {
  const Choices({
    super.key,
    required this.values,
    required this.label,
    required this.selected,
    required this.onPick,
    this.icon,
    this.center = false,
  });
  final List<T> values;
  final String Function(T) label;
  final IconData Function(T)? icon;
  final T? selected;
  final ValueChanged<T> onPick;
  final bool center;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: center ? WrapAlignment.center : WrapAlignment.start,
    children: [
      for (final v in values)
        ChoicePill(
          label: label(v),
          icon: icon?.call(v),
          on: v == selected,
          onTap: () => onPick(v),
        ),
    ],
  );
}

class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
  });
  final String label;
  final IconData? icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final ink = on ? c.onLight : c.text;
    return Press(
      onTap: onTap,
      label: label,
      selected: on,
      child: AnimatedContainer(
        duration: Motion.quick,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: on ? c.light : c.raised,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (icon != null) Icon(icon, size: 20, color: ink),
            Flexible(
              child: Text(
                label,
                style: Type.small.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A bar that glides to its value.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.value,
    this.color,
    this.height = 8,
    this.label,
  });
  final double value;
  final Color? color;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value * 100).round()}%',
    child: Container(
      height: height,
      decoration: ShapeDecoration(
        color: context.c.line,
        shape: const StadiumBorder(),
      ),
      child: Glide(
        value: value.clamp(0, 1),
        builder: (_, v, _) => FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: v,
          child: v < .005
              ? null
              : DecoratedBox(
                  decoration: ShapeDecoration(
                    color: color ?? context.c.light,
                    shape: const StadiumBorder(),
                  ),
                ),
        ),
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            header: true,
            child: Text(text, style: Type.heading),
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A sentence with an icon: advice, privacy, a reason why.
class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = Ic.info, this.color});
  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 10,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 1),
        child: Icon(icon, size: 18, color: color ?? context.c.muted),
      ),
      Expanded(
        child: Text(
          text,
          style: Type.small.copyWith(color: color ?? context.c.muted),
        ),
      ),
    ],
  );
}

/// The small lamp that opens SOS from every page.
class SosLamp extends StatelessWidget {
  const SosLamp({super.key});

  @override
  Widget build(BuildContext context) => Press(
    label: tr('SOS'),
    hint: tr('Opens help for a craving'),
    scale: .88,
    onTap: () => unawaited(context.push('/sos')),
    child: Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: context.c.light,
        ),
        child: Icon(Ic.lighthouse, size: 24, color: context.c.onLight),
      ),
    ),
  );
}

/// A page below the four main ones: back, a large title, content, and one
/// action that stays in reach.
class SubPage extends StatelessWidget {
  const SubPage({
    super.key,
    required this.children,
    this.title,
    this.bottom,
    this.sos = true,
    this.close = false,
    this.onBack,
  });
  final String? title;
  final List<Widget> children;
  final Widget? bottom;
  final bool sos;
  final bool close;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                IconTap(
                  close ? Ic.close : Ic.back,
                  label: close ? tr('Close') : tr('Back'),
                  onTap: onBack ?? () => leave(context),
                ),
                const Spacer(),
                if (sos) const SosLamp(),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                Gap.edge,
                8,
                Gap.edge,
                bottom == null ? MediaQuery.paddingOf(context).bottom + 32 : 24,
              ),
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Semantics(
                      container: true,
                      header: true,
                      child: Text(title!, style: Type.title),
                    ),
                  ),
                for (final (i, w) in children.indexed)
                  Appear(index: i, child: w),
              ],
            ),
          ),
          if (bottom != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                Gap.edge,
                8,
                Gap.edge,
                MediaQuery.paddingOf(context).bottom + 12,
              ),
              child: bottom,
            ),
        ],
      ),
    ),
  );
}

void leave(BuildContext context) =>
    context.canPop() ? context.pop() : context.go('/');

/// A panel from below, with a title and its own scroll.
Future<T?> showPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  backgroundColor: context.c.surface,
  barrierColor: const Color(0xAA050D14),
  elevation: 0,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(Corner.sheet)),
  ),
  sheetAnimationStyle: AnimationStyle(
    duration: Motion.of(context, Motion.base),
    curve: Motion.change,
  ),
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .9,
    ),
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Gap.edge,
        12,
        Gap.edge,
        20 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: ShapeDecoration(
                color: context.c.line,
                shape: const StadiumBorder(),
              ),
            ),
          ),
          Builder(builder: builder),
        ],
      ),
    ),
  ),
);

/// Asks before something that cannot be undone.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
}) async =>
    await showPanel<bool>(
      context,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(title, style: Type.heading),
          Text(body, style: Type.body.copyWith(color: context.c.muted)),
          const SizedBox(height: 4),
          SoftButton(tr('Keep it'), onTap: () => Navigator.pop(context, false)),
          TextAction(
            yes,
            color: context.c.coral,
            onTap: () => Navigator.pop(context, true),
          ),
        ],
      ),
    ) ??
    false;

/// A short message at the bottom, with an optional way back.
void showToast(
  BuildContext context,
  String text, {
  String? action,
  VoidCallback? onAction,
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(
      text: text,
      action: action,
      onAction: onAction,
      onGone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({
    required this.text,
    required this.onGone,
    this.action,
    this.onAction,
  });
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.base);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(_c.forward());
    _timer = Timer(
      Duration(seconds: widget.action == null ? 3 : 6),
      () => unawaited(_go()),
    );
  }

  Future<void> _go() async {
    _timer?.cancel();
    if (!mounted) return;
    await _c.reverse();
    widget.onGone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = CurvedAnimation(parent: _c, curve: Motion.enter);
    final still = Motion.reduced(context);
    return Positioned(
      left: 16,
      right: 16,
      bottom: MediaQuery.paddingOf(context).bottom + 92,
      child: AnimatedBuilder(
        animation: a,
        builder: (_, child) => Opacity(
          opacity: a.value,
          child: Transform.translate(
            offset: Offset(0, still ? 0 : 24 * (1 - a.value)),
            child: child,
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Semantics(
            liveRegion: true,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: BoxDecoration(
                color: context.c.text,
                borderRadius: BorderRadius.circular(Corner.card),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        widget.text,
                        style: Type.small.copyWith(color: context.c.ground),
                      ),
                    ),
                  ),
                  if (widget.action != null)
                    TextAction(
                      widget.action!,
                      color: context.c.dark
                          ? Palette.day.lightText
                          : Palette.night.lightText,
                      onTap: () {
                        widget.onAction?.call();
                        unawaited(_go());
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A place with nothing in it yet: says what will be here and how.
class Empty extends StatelessWidget {
  const Empty({
    super.key,
    required this.title,
    required this.body,
    this.art,
    this.action,
    this.onAction,
  });
  final String title, body;
  final Widget? art;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      spacing: 8,
      children: [
        ?art,
        Text(title, style: Type.heading, textAlign: TextAlign.center),
        Text(
          body,
          textAlign: TextAlign.center,
          style: Type.body.copyWith(color: context.c.muted),
        ),
        if (action != null) ...[
          const SizedBox(height: 8),
          SoftButton(action!, onTap: onAction, wide: false),
        ],
      ],
    ),
  );
}

/// Used wherever the user presses something that has finished well.
void feelDone() {
  Feel.settle();
  Feel.play(Sfx.done);
}
