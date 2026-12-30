import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Every tab screen uses this wrapper: safe-area padding at the top,
/// consistent background, and scroll by default.
class Screen extends StatelessWidget {
  const Screen({super.key, required this.children, this.scroll = true});

  final List<Widget> children;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final content = _Gap(
      gap: Spacing.lg,
      children: [
        for (var i = 0; i < children.length; i++)
          Entrance(index: i, child: children[i]),
      ],
    );
    final bottom = MediaQuery.paddingOf(context).bottom;
    final padding = EdgeInsets.fromLTRB(
      Spacing.xl,
      Spacing.lg,
      Spacing.xl,
      Spacing.xl + bottom,
    );
    return SafeArea(
      bottom: false,
      child: scroll
          ? SingleChildScrollView(
              padding: padding,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: content,
            )
          : Padding(padding: padding, child: content),
    );
  }
}

/// A Column with a fixed gap between children (CSS `gap`).
class _Gap extends StatelessWidget {
  const _Gap({required this.children, required this.gap});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: children,
  );
}

class ScreenTitle extends StatelessWidget {
  const ScreenTitle({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Spacing.xs,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(
            color: AppColors.text,
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
          ),
        ),
      ),
      if (subtitle != null)
        Text(
          subtitle!,
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: FontSizes.body,
          ),
        ),
    ],
  );
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.accent,
    this.valueWidget,
  });
  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final Color? accent;

  /// Replaces the plain value text (e.g. an [AnimatedCount]); [value] still feeds screen readers.
  final Widget? valueWidget;

  static const valueStyle = TextStyle(
    color: AppColors.text,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
    fontFeatures: tabularFigures,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: hint != null ? '$label: $value. $hint' : '$label: $value',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.all(Spacing.lg),
      decoration: cardDecoration(accent: accent, radius: Radii.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Spacing.xs,
        children: [
          if (icon != null)
            Container(
              width: 34,
              height: 34,
              margin: const EdgeInsets.only(bottom: Spacing.xs),
              decoration: BoxDecoration(
                color: (accent ?? AppColors.primary).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(Radii.sm + 2),
              ),
              child: Icon(icon, size: 19, color: accent ?? AppColors.primary),
            ),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: FontSizes.small,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: valueWidget ?? Text(value, style: valueStyle),
          ),
          if (hint != null)
            Text(
              hint!,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: FontSizes.small,
              ),
            ),
        ],
      ),
    ),
  );
}

enum ButtonVariant { primary, secondary, danger }

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.title,
    required this.onPressed,
    this.variant = ButtonVariant.primary,
    this.disabled = false,
    this.semanticsHint,
    this.icon,
  });

  final String title;
  final VoidCallback onPressed;
  final ButtonVariant variant;
  final bool disabled;
  final String? semanticsHint;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (variant) {
      ButtonVariant.primary => (
        AppColors.primary,
        AppColors.primary,
        AppColors.onPrimary,
      ),
      ButtonVariant.secondary => (
        AppColors.surfaceAlt,
        AppColors.border,
        AppColors.text,
      ),
      ButtonVariant.danger => (
        const Color(0xFF3A1418),
        AppColors.danger,
        AppColors.text,
      ),
    };
    return Semantics(
      button: true,
      enabled: !disabled,
      hint: semanticsHint,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: disabled ? 0.4 : 1,
        child: Pressable(
          onTap: disabled ? null : onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(
              minHeight: 52,
            ), // comfortable touch target
            decoration: ShapeDecoration(
              color: variant == ButtonVariant.primary ? null : bg,
              gradient: variant == ButtonVariant.primary
                  ? primaryGradient
                  : null,
              shape: StadiumBorder(
                side: BorderSide(color: border.withValues(alpha: 0.9)),
              ),
              shadows: variant == ButtonVariant.primary && !disabled
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.28),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            padding: const EdgeInsets.symmetric(
              vertical: Spacing.md + 2,
              horizontal: Spacing.xl,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              spacing: Spacing.sm,
              children: [
                if (icon != null) Icon(icon, size: 20, color: fg),
                Flexible(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: fg,
                      fontSize: FontSizes.body,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.description,
    required this.children,
  });
  final String title;
  final String? description;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Spacing.lg + 2),
    decoration: cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Spacing.sm,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.text,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (description != null)
          Text(
            description!,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: FontSizes.small,
              height: 1.45,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: Spacing.xs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Spacing.md,
            children: children,
          ),
        ),
      ],
    ),
  );
}

/// A label with − and + round buttons. One adjustable element for screen readers.
class StepperField extends StatelessWidget {
  const StepperField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.min,
    required this.max,
    this.step = 1,
    this.format,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final int step;
  final String Function(int)? format;

  @override
  Widget build(BuildContext context) {
    final display = format?.call(value) ?? '$value';
    void dec() => onChanged((value - step).clamp(min, max));
    void inc() => onChanged((value + step).clamp(min, max));
    return Semantics(
      label: label,
      value: display,
      increasedValue:
          format?.call((value + step).clamp(min, max)) ??
          '${(value + step).clamp(min, max)}',
      decreasedValue:
          format?.call((value - step).clamp(min, max)) ??
          '${(value - step).clamp(min, max)}',
      onIncrease: value < max ? inc : null,
      onDecrease: value > min ? dec : null,
      child: ExcludeSemantics(
        child: Row(
          spacing: Spacing.md,
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: FontSizes.body,
                ),
              ),
            ),
            _RoundButton(symbol: '−', onTap: value > min ? dec : null),
            SizedBox(
              width: 44,
              child: Text(
                display,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  fontFeatures: tabularFigures,
                ),
              ),
            ),
            _RoundButton(symbol: '+', onTap: value < max ? inc : null),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.symbol, required this.onTap});
  final String symbol;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? 0.3 : 1,
    child: Pressable(
      onTap: onTap,
      scale: 0.88,
      child: DecoratedBox(
        decoration: const ShapeDecoration(
          color: AppColors.surfaceAlt,
          shape: CircleBorder(side: BorderSide(color: AppColors.border)),
        ),
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: Text(
              symbol,
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.labelFor,
  });

  final List<T> options;
  final T? value;
  final ValueChanged<T> onChanged;
  final String Function(T)? labelFor;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Spacing.sm,
    runSpacing: Spacing.sm,
    children: [
      for (final option in options)
        Builder(
          builder: (context) {
            final selected = option == value;
            final label = labelFor?.call(option) ?? '$option';
            return Semantics(
              inMutuallyExclusiveGroup: true,
              checked: selected,
              button: true,
              label: label,
              excludeSemantics: true,
              child: Pressable(
                onTap: selected ? () {} : () => onChanged(option),
                haptic: !selected,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  padding: const EdgeInsets.symmetric(
                    vertical: Spacing.sm + 1,
                    horizontal: Spacing.md + 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primaryDim
                        : AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(Radii.pill),
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: selected ? AppColors.primary : AppColors.textMuted,
                      fontSize: FontSizes.small,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ],
  );
}

/// A thin rounded progress bar.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.fraction,
    this.color = AppColors.primary,
    this.height = 8,
  });
  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height / 2),
    child: Container(
      height: height,
      color: AppColors.surfaceAlt,
      alignment: Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: fraction.clamp(0, 1).toDouble()),
        duration: reduceMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, f, _) => FractionallySizedBox(
          widthFactor: f,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height / 2),
              gradient: LinearGradient(
                colors: [Color.lerp(color, Colors.white, 0.25)!, color],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Rebuilds with DateTime.now() every [interval], and immediately when the app
/// returns to the foreground (timers do not fire while in the background).
class NowBuilder extends StatefulWidget {
  const NowBuilder({
    super.key,
    this.interval = const Duration(seconds: 1),
    required this.builder,
  });
  final Duration interval;
  final Widget Function(BuildContext context, int nowMs) builder;

  @override
  State<NowBuilder> createState() => _NowBuilderState();
}

class _NowBuilderState extends State<NowBuilder> with WidgetsBindingObserver {
  int _now = DateTime.now().millisecondsSinceEpoch;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.interval, (_) => _tick());
  }

  void _tick() => setState(() => _now = DateTime.now().millisecondsSinceEpoch);

  @override
  void didUpdateWidget(NowBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.interval != widget.interval) _start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _now);
}

/// A tappable text link.
class TextLink extends StatelessWidget {
  const TextLink(
    this.text, {
    super.key,
    required this.onTap,
    this.muted = false,
    this.underline = false,
  });
  final String text;
  final VoidCallback onTap;
  final bool muted;
  final bool underline;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
        child: Text(
          text,
          style: TextStyle(
            color: muted ? AppColors.textMuted : AppColors.primary,
            fontSize: FontSizes.small,
            fontWeight: muted ? FontWeight.w400 : FontWeight.w700,
            decoration: underline ? TextDecoration.underline : null,
            decorationColor: AppColors.primary,
          ),
        ),
      ),
    ),
  );
}

/// Native-feeling confirm dialog. Returns true when the confirm action is chosen.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message != null ? Text(message) : null,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(cancelLabel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: destructive
              ? TextButton.styleFrom(foregroundColor: AppColors.danger)
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<void> infoDialog(
  BuildContext context,
  String title, [
  String? message,
]) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: message != null ? Text(message) : null,
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('OK'),
      ),
    ],
  ),
);

const mutedSmall = TextStyle(
  color: AppColors.textMuted,
  fontSize: FontSizes.small,
  height: 1.45,
);
const bodyText = TextStyle(
  color: AppColors.text,
  fontSize: FontSizes.body,
  height: 1.45,
);
const kickerStyle = TextStyle(
  color: AppColors.textMuted,
  fontSize: FontSizes.small,
  letterSpacing: 1.5,
);
