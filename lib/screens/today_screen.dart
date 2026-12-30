import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/calc.dart';
import '../domain/format.dart';
import '../domain/milestones.dart';
import '../domain/time.dart';
import '../domain/tips.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/brand_mark.dart';
import '../widgets/common.dart';
import '../widgets/dashboard.dart';
import '../widgets/motion.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    if (settings == null) return const SizedBox.shrink();

    return NowBuilder(
      builder: (context, now) {
        final date = DateTime.fromMillisecondsSinceEpoch(now);
        final progress = computeProgress(settings, store.events, now);
        final milestone = nextMilestone(progress.elapsedMs);
        final day = splitDuration(progress.elapsedMs).days + 1;
        final resistedText = progress.cravingsFaced == 0
            ? 'No cravings logged yet. You\'ve got this.'
            : '${progress.resisted} of ${progress.cravingsFaced} cravings resisted';

        return Screen(
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(greetingFor(date).toUpperCase(), style: kickerStyle),
                      Semantics(
                        header: true,
                        child: Text(
                          'Day $day',
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 32,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const BrandMark(size: 46),
              ],
            ),

            // Timer hero
            Container(
              padding: const EdgeInsets.symmetric(
                vertical: Spacing.xl,
                horizontal: Spacing.lg,
              ),
              decoration: cardDecoration(
                accent: AppColors.primary,
                raised: true,
              ),
              child: Semantics(
                container: true,
                excludeSemantics: true,
                label:
                    'Smoke-free for ${formatElapsed(progress.elapsedMs)}, since ${formatDateTime(settings.quitAt)}',
                child: Column(
                  spacing: Spacing.xs,
                  children: [
                    const Text('SMOKE-FREE FOR', style: kickerStyle),
                    MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.4,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RollingText(
                          formatElapsed(progress.elapsedMs),
                          style: const TextStyle(
                            color: AppColors.text,
                            fontSize: 44,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                            fontFeatures: tabularFigures,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: Spacing.md,
                        vertical: Spacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bg.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: Text(
                        'since ${formatDateTime(settings.quitAt)}',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: FontSizes.small,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Stats
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Spacing.md,
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Cigarettes avoided',
                      value: '${progress.avoidedCigarettes.floor()}',
                      icon: Icons.smoke_free_rounded,
                      valueWidget: AnimatedCount(
                        value: progress.avoidedCigarettes.floorToDouble(),
                        format: (v) => '${v.round()}',
                        style: StatCard.valueStyle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: StatCard(
                      label: 'Money saved',
                      value: formatMoney(
                        progress.moneySaved,
                        settings.currency,
                      ),
                      icon: Icons.savings_rounded,
                      accent: AppColors.success,
                      valueWidget: AnimatedCount(
                        value: progress.moneySaved,
                        format: (v) => formatMoney(v, settings.currency),
                        style: StatCard.valueStyle,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SosButton(onPressed: () => context.push('/sos')),

            // Smoke-free ring
            Container(
              padding: const EdgeInsets.all(Spacing.lg),
              decoration: cardDecoration(),
              child: Column(
                spacing: Spacing.sm,
                children: [
                  ProgressDial(
                    fraction: progress.smokeFreePct / 100,
                    value: formatPercent(progress.smokeFreePct),
                    caption: 'Smoke-free',
                  ),
                  Text(
                    resistedText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: FontSizes.body,
                    ),
                  ),
                ],
              ),
            ),

            if (milestone != null)
              NextMilestoneCard(
                progress: milestone,
                onTap: () => context.go('/milestones'),
              )
            else
              const Text(
                'Every milestone on the timeline is unlocked.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.success,
                  fontSize: FontSizes.body,
                ),
              ),

            _TipCard(tip: tipForDay(date)),
          ],
        );
      },
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard({required this.tip});
  final String tip;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(Spacing.lg + 2),
    decoration: cardDecoration(accent: const Color(0xFFA78BFA)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.md,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFFA78BFA).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: const Icon(
            Icons.lightbulb_rounded,
            color: Color(0xFFC4B5FD),
            size: 22,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Spacing.xs,
            children: [
              const Text('TIP OF THE DAY', style: kickerStyle),
              Text(tip, style: bodyText),
            ],
          ),
        ),
      ],
    ),
  );
}
