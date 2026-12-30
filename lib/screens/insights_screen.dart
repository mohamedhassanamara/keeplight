import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/analytics.dart';
import '../domain/format.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/charts.dart';
import '../widgets/common.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  static const _ranges = [7, 30, 90];
  int _range = 30;
  bool _generating = false;

  Future<void> _addDemoData() async {
    final store = context.read<AppStore>();
    setState(() => _generating = true);
    try {
      await store.importEvents(
        makeDemoEvents(DateTime.now().millisecondsSinceEpoch, 90),
      );
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    if (settings == null) return const SizedBox.shrink();

    return NowBuilder(
      interval: const Duration(minutes: 1),
      builder: (context, now) {
        final buckets = dailyCounts(store.events, _range, now);
        final summary = summarize(buckets);
        final sinceMs = buckets.isNotEmpty ? buckets.first.dayStart : now;
        final hours = hourlyHazard(store.events, sinceMs);
        final peak = peakHour(hours);
        final covered = dangerHours(settings.dangerWindows);

        final peakText = peak != null
            ? 'Most cravings hit between ${formatClock(peak.hour, 0)} and ${formatClock((peak.hour + 1) % 24, 0)} (${peak.total} in this period).'
            : 'Log a few cravings to see your daily pattern.';
        final suggestion = peak != null && !covered.contains(peak.hour)
            ? 'That hour is not one of your danger windows. Add one in Settings to get a reminder before it.'
            : null;
        // floor: 99.6% must never display as 100%.
        final resistedText = summary.resistedShare == null
            ? '–'
            : '${(summary.resistedShare! * 100).floor()}%';

        return Screen(
          children: [
            const ScreenTitle(title: 'Insights'),
            ChoiceChips<int>(
              options: _ranges,
              value: _range,
              onChanged: (r) => setState(() => _range = r),
              labelFor: (r) => '$r days',
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Spacing.md,
                children: [
                  Expanded(
                    child: StatCard(
                      label: 'Cravings per day',
                      value: summary.perDay.toStringAsFixed(1),
                    ),
                  ),
                  Expanded(
                    child: StatCard(
                      label: 'Resisted',
                      value: resistedText,
                      hint:
                          '${summary.resisted} resisted · ${summary.slips} ${summary.slips == 1 ? 'slip' : 'slips'}',
                    ),
                  ),
                ],
              ),
            ),
            Section(
              title: 'Daily trend',
              description: 'Shorter bars over time mean cravings are fading.',
              children: [TrendChart(buckets: buckets)],
            ),
            Section(
              title: 'When cravings hit',
              description: 'Cravings by hour of day in this period. Amber ticks mark your danger windows.',
              children: [
                HazardChart(
                  buckets: hours,
                  dangerHours: covered,
                  peakHour: peak?.hour,
                ),
                Text(peakText, style: bodyText),
                if (suggestion != null)
                  Text(
                    suggestion,
                    style: const TextStyle(
                      color: AppColors.warning,
                      fontSize: FontSizes.small,
                      height: 1.45,
                    ),
                  ),
              ],
            ),
            if (kDebugMode)
              Section(
                title: 'Developer tools',
                description: 'Only visible in debug builds.',
                children: [
                  PrimaryButton(
                    variant: ButtonVariant.secondary,
                    title: _generating
                        ? 'Generating…'
                        : 'Add 90 days of demo data',
                    disabled: _generating,
                    onPressed: _addDemoData,
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
