import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/calc.dart';
import '../domain/format.dart';
import '../domain/labels.dart';
import '../domain/types.dart';
import '../services/haptics.dart';
import '../store/app_store.dart';
import '../theme/theme.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';

class LogScreen extends StatefulWidget {
  const LogScreen({super.key});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  int? _undoId;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  void _showUndo(int id) {
    _undoTimer?.cancel();
    setState(() => _undoId = id);
    // Hide the undo bar 5 seconds after the latest log.
    _undoTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _undoId = null);
    });
  }

  Future<void> _logResisted() async {
    final event = await context.read<AppStore>().logEvent(
      CravingEvent(
        type: EventType.resisted,
        at: DateTime.now().millisecondsSinceEpoch,
        cigarettes: 0,
        source: EventSource.manual,
      ),
    );
    Haptics.sessionComplete();
    _showUndo(event.id!);
  }

  Future<void> _undo() async {
    final id = _undoId;
    if (id == null) return;
    _undoTimer?.cancel();
    await context.read<AppStore>().removeEvent(id);
    if (mounted) setState(() => _undoId = null);
  }

  Future<void> _confirmDelete(CravingEvent event) async {
    final store = context.read<AppStore>();
    final ok = await confirmDialog(
      context,
      title: 'Delete this entry?',
      message:
          'Use this for mistakes. Slips are useful data, so keep real ones.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok) await store.removeEvent(event.id!);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final settings = store.settings;
    if (settings == null) return const SizedBox.shrink();
    final events = store.events;

    return NowBuilder(
      interval: const Duration(minutes: 1),
      builder: (context, now) {
        final progress = computeProgress(settings, events, now);
        final subtitle = progress.cravingsFaced == 0
            ? 'Every urge you ride counts.'
            : '${progress.resisted} of ${progress.cravingsFaced} cravings resisted · ${formatPercent(progress.smokeFreePct)} smoke-free';

        return Screen(
          children: [
            ScreenTitle(title: 'Log', subtitle: subtitle),
            Row(
              spacing: Spacing.md,
              children: [
                Expanded(
                  child: _BigButton(
                    icon: Icons.verified_user,
                    label: 'I resisted an urge',
                    background: AppColors.primary,
                    foreground: AppColors.onPrimary,
                    onTap: _logResisted,
                  ),
                ),
                Expanded(
                  child: _BigButton(
                    icon: Icons.directions_walk,
                    label: 'I slipped',
                    background: AppColors.surfaceAlt,
                    foreground: AppColors.text,
                    bordered: true,
                    onTap: () => context.push('/slip'),
                  ),
                ),
              ],
            ),
            if (_undoId != null)
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Spacing.md,
                    vertical: Spacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryDim,
                    borderRadius: BorderRadius.circular(Radii.md),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Logged. That one counts.',
                          style: bodyText,
                        ),
                      ),
                      TextButton(
                        onPressed: _undo,
                        child: const Text(
                          'Undo',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: FontSizes.body,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Text(
              'Your timer never resets. Slips only adjust your success rate.',
              textAlign: TextAlign.center,
              style: mutedSmall,
            ),
            Section(
              title: 'Recent',
              description: 'Long-press an entry to delete a mistake.',
              children: [
                if (events.isEmpty)
                  const Text('Nothing logged yet.', style: mutedSmall),
                for (final e in events.take(30))
                  EventRow(event: e, onLongPress: () => _confirmDelete(e)),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.bordered = false,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  final bool bordered;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Pressable(
      onTap: onTap,
      scale: 0.95,
      child: Container(
        constraints: const BoxConstraints(minHeight: 128),
        padding: const EdgeInsets.all(Spacing.md),
        decoration: bordered
            ? cardDecoration()
            : BoxDecoration(
                gradient: primaryGradient,
                borderRadius: BorderRadius.circular(Radii.lg),
                boxShadow: [
                  BoxShadow(
                    color: background.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: Spacing.sm,
          children: [
            Icon(icon, size: 34, color: foreground),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: foreground,
                fontSize: FontSizes.body,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class EventRow extends StatelessWidget {
  const EventRow({super.key, required this.event, required this.onLongPress});
  final CravingEvent event;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final resisted = event.type == EventType.resisted;
    final title = resisted
        ? 'Rode an urge'
        : 'Slip: ${event.cigarettes} ${event.cigarettes == 1 ? 'cigarette' : 'cigarettes'}';
    final details = [
      formatDateTime(event.at),
      if (event.source == EventSource.sos) 'via SOS',
      if (event.trigger != null) triggerLabel(event.trigger!),
    ].join(' · ');

    return Semantics(
      hint: 'Long press to delete this entry',
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.all(Spacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: Row(
            spacing: Spacing.md,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: resisted ? AppColors.primary : AppColors.border,
                ),
                child: Icon(
                  resisted ? Icons.verified_user : Icons.directions_walk,
                  size: 18,
                  color: resisted ? AppColors.onPrimary : AppColors.text,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontSize: FontSizes.body,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      details,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: FontSizes.small,
                      ),
                    ),
                    if (event.note != null)
                      Text(
                        '“${event.note}”',
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: FontSizes.small,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
