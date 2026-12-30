import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/calc.dart';
import '../domain/format.dart';
import '../domain/milestones.dart';
import '../domain/time.dart';
import '../domain/types.dart';
import '../domain/wishlist.dart';
import '../services/media.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

class MilestonesScreen extends StatelessWidget {
  const MilestonesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final quitAt = context.select<AppStore, int?>((s) => s.settings?.quitAt);
    if (quitAt == null) return const SizedBox.shrink();

    return SafeArea(
      bottom: false,
      child: NowBuilder(
        builder: (context, now) {
          final elapsed = (now - quitAt).clamp(0, 1 << 62);
          final unlockedCount = milestones
              .where((m) => isUnlocked(m, elapsed))
              .length;
          // ListView.builder only builds rows near the screen.
          return ListView.builder(
            // The tab bar is translucent and drawn over the list, so pad past it.
            padding: EdgeInsets.fromLTRB(
              Spacing.xl,
              Spacing.lg,
              Spacing.xl,
              Spacing.xl + MediaQuery.paddingOf(context).bottom,
            ),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: milestones.length + 2,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: Spacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: Spacing.sm,
                    children: [
                      ScreenTitle(
                        title: 'Milestones',
                        subtitle:
                            '$unlockedCount of ${milestones.length} unlocked',
                      ),
                      const Text(milestoneNote, style: mutedSmall),
                    ],
                  ),
                );
              }
              if (index == milestones.length + 1) return const MoneyTracker();
              final i = index - 1;
              return Entrance(
                index: index,
                child: MilestoneCard(
                  key: ValueKey(milestones[i].id),
                  milestone: milestones[i],
                  elapsedMs: elapsed,
                  isLast: i == milestones.length - 1,
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class MilestoneCard extends StatefulWidget {
  const MilestoneCard({
    super.key,
    required this.milestone,
    required this.elapsedMs,
    required this.isLast,
  });
  final Milestone milestone;
  final int elapsedMs;
  final bool isLast;

  @override
  State<MilestoneCard> createState() => _MilestoneCardState();
}

class _MilestoneCardState extends State<MilestoneCard> {
  bool _expanded = false;

  Future<void> _confirmRemove() async {
    final store = context.read<AppStore>();
    final ok = await confirmDialog(
      context,
      title: 'Remove this selfie?',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (ok) await store.removeSelfie(widget.milestone.id);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.milestone;
    final selfie = context.select<AppStore, MilestoneSelfie?>(
      (s) => s.selfies[m.id],
    );
    final unlocked = isUnlocked(m, widget.elapsedMs);
    final status = unlocked
        ? 'Unlocked'
        : 'Unlocks in ${formatCountdown(m.offsetMs - widget.elapsedMs)}';
    final selfieOk = selfie != null && Media.exists(selfie.path);
    void openCamera() => context.push('/selfie/${m.id}');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Spacing.md,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: unlocked ? primaryGradient : null,
                    color: unlocked ? null : AppColors.surfaceAlt,
                    border: Border.all(
                      color: unlocked ? AppColors.primary : AppColors.border,
                    ),
                    boxShadow: unlocked
                        ? [
                            BoxShadow(
                              color: AppColors.primary.withValues(alpha: 0.45),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    unlocked ? Icons.check : Icons.lock,
                    size: 14,
                    color: unlocked ? AppColors.onPrimary : AppColors.textMuted,
                  ),
                ),
                if (!widget.isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: unlocked
                              ? [
                                  AppColors.primary,
                                  AppColors.primary.withValues(alpha: 0.4),
                                ]
                              : [AppColors.border, AppColors.border],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: Spacing.md),
              child: Opacity(
                opacity: unlocked ? 1 : 0.75,
                child: Semantics(
                  button: true,
                  expanded: _expanded,
                  hint: 'Shows details and sources',
                  child: Material(
                    type: MaterialType.transparency,
                    child: Ink(
                      decoration: cardDecoration(
                        accent: unlocked ? AppColors.success : null,
                        radius: Radii.lg,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(Radii.lg),
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Padding(
                          padding: const EdgeInsets.all(Spacing.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: Spacing.xs,
                            children: [
                              Text(
                                m.label,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: FontSizes.small,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                m.title,
                                style: const TextStyle(
                                  color: AppColors.text,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(m.summary, style: mutedSmall),
                              Text(
                                status,
                                style: unlocked
                                    ? const TextStyle(
                                        color: AppColors.success,
                                        fontSize: FontSizes.small,
                                        fontWeight: FontWeight.w700,
                                      )
                                    : const TextStyle(
                                        color: AppColors.warning,
                                        fontSize: FontSizes.small,
                                        fontFeatures: tabularFigures,
                                      ),
                              ),
                              if (unlocked)
                                if (selfieOk)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: Spacing.sm,
                                    ),
                                    child: Row(
                                      spacing: Spacing.md,
                                      children: [
                                        Semantics(
                                          label: 'Your selfie for ${m.label}',
                                          image: true,
                                          child: Container(
                                            width: 72,
                                            height: 72,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: AppColors.primary,
                                                width: 2,
                                              ),
                                              image: DecorationImage(
                                                image: FileImage(
                                                  File(
                                                    Media.resolve(selfie.path)
                                                        .path,
                                                  ),
                                                ),
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              formatDate(selfie.takenAt),
                                              style: const TextStyle(
                                                color: AppColors.textMuted,
                                                fontSize: FontSizes.small,
                                              ),
                                            ),
                                            TextLink(
                                              'Retake',
                                              onTap: openCamera,
                                            ),
                                            TextLink(
                                              'Remove',
                                              muted: true,
                                              onTap: _confirmRemove,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  TextLink(
                                    '📸 Take a milestone selfie',
                                    onTap: openCamera,
                                  ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 200),
                                alignment: Alignment.topCenter,
                                child: _expanded
                                    ? Padding(
                                        padding: const EdgeInsets.only(
                                          top: Spacing.sm,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          spacing: Spacing.sm,
                                          children: [
                                            Text(
                                              m.detail,
                                              style: const TextStyle(
                                                color: AppColors.text,
                                                fontSize: FontSizes.small,
                                                height: 1.5,
                                              ),
                                            ),
                                            for (final source in m.sources)
                                              TextLink(
                                                '${source.name} ↗',
                                                underline: true,
                                                onTap: () => launchUrl(
                                                  Uri.parse(source.url),
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                ),
                                              ),
                                          ],
                                        ),
                                      )
                                    : const SizedBox(width: double.infinity),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MoneyTracker extends StatefulWidget {
  const MoneyTracker({super.key});

  @override
  State<MoneyTracker> createState() => _MoneyTrackerState();
}

class _MoneyTrackerState extends State<MoneyTracker> {
  final _title = TextEditingController();
  final _price = TextEditingController();

  @override
  void initState() {
    super.initState();
    _title.addListener(() => setState(() {}));
    _price.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    if (settings == null) return const SizedBox.shrink();
    final currency = settings.currency;

    return NowBuilder(
      interval: const Duration(
        minutes: 1,
      ), // money only needs a minute-level refresh
      builder: (context, now) {
        final saved = computeProgress(settings, store.events, now).moneySaved;
        final progress = allocateSavings(saved, store.wishlist);
        final price = parseDecimal(_price.text);
        final canAdd =
            _title.text.trim().isNotEmpty && price != null && price > 0;

        Future<void> add() async {
          if (!canAdd) return;
          await store.addWish(_title.text.trim(), price);
          _title.clear();
          _price.clear();
          if (context.mounted) FocusScope.of(context).unfocus();
        }

        Future<void> confirmRemove(WishProgress p) async {
          final ok = await confirmDialog(
            context,
            title: 'Remove "${p.item.title}"?',
            confirmLabel: 'Remove',
            destructive: true,
          );
          if (ok) await store.removeWish(p.item.id);
        }

        return Section(
          title: 'Money tracker',
          description:
              '${formatMoney(saved, currency)} not spent on cigarettes so far. Your wishlist fills cheapest first, like a savings jar. Long-press an item to remove it.',
          children: [
            if (progress.isEmpty)
              const Text(
                'Add something you would enjoy buying instead.',
                style: mutedSmall,
              ),
            for (final p in progress)
              Semantics(
                hint: 'Long press to remove',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => confirmRemove(p),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Spacing.xs,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(p.item.title, style: bodyText)),
                          Text(
                            formatMoney(p.item.price, currency),
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: FontSizes.body,
                            ),
                          ),
                        ],
                      ),
                      ProgressTrack(
                        fraction: p.fraction,
                        color: p.affordable
                            ? AppColors.success
                            : AppColors.primary,
                      ),
                      Text(
                        p.affordable
                            ? 'Covered. Treat yourself.'
                            : '${formatMoney(p.remaining, currency)} to go',
                        style: p.affordable
                            ? const TextStyle(
                                color: AppColors.success,
                                fontSize: FontSizes.small,
                                fontWeight: FontWeight.w700,
                              )
                            : const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: FontSizes.small,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            Row(
              spacing: Spacing.sm,
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _title,
                    maxLength: 40,
                    style: const TextStyle(color: AppColors.text),
                    decoration: const InputDecoration(
                      hintText: 'Wish (e.g. running shoes)',
                      counterText: '',
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _price,
                    maxLength: 8,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: const TextStyle(color: AppColors.text),
                    decoration: const InputDecoration(
                      hintText: 'Price',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            PrimaryButton(
              variant: ButtonVariant.secondary,
              title: 'Add to wishlist',
              disabled: !canAdd,
              onPressed: add,
            ),
          ],
        );
      },
    );
  }
}
