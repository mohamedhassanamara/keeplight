import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/types.dart';
import '../../services/notifications.dart';
import '../../store/app_store.dart';
import '../coast/coast.dart';
import '../settings/about_page.dart' show healthNotes;
import '../settings/number_fields.dart';
import '../slip/new_date_page.dart' show DatePick;

/// Under two minutes: when, how much, one reason, one plan, the health note.
/// Help for a craving is one tap away on every step.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with SingleTickerProviderStateMixin {
  int _step = 0;
  bool? _stopped; // already smoke-free
  int _at = DateTime.now().millisecondsSinceEpoch;
  late Settings _s = context.read<AppStore>().settings.copyWith(
    currency: _currency(),
  );
  final _reason = TextEditingController();
  Trigger? _trigger;
  String? _then;
  bool _remind = false, _busy = false;

  final _weather = ValueNotifier(const Weather(lamp: 0));
  late final _lamp = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  static const _steps = 5;

  static String _currency() =>
      switch (WidgetsBinding.instance.platformDispatcher.locale.countryCode) {
        'TN' => 'TND',
        'US' => 'USD',
        'GB' => 'GBP',
        'CA' => 'CAD',
        'AU' => 'AUD',
        'CH' => 'CHF',
        'MA' => 'MAD',
        'DZ' => 'DZD',
        'AE' => 'AED',
        'QA' => 'QAR',
        _ => 'EUR',
      };

  @override
  void initState() {
    super.initState();
    _lamp.addListener(
      () => _weather.value = Weather(
        lamp: Curves.easeOutCubic.transform(_lamp.value),
      ),
    );
  }

  @override
  void dispose() {
    _lamp.dispose();
    _weather.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _next() {
    FocusManager.instance.primaryFocus?.unfocus();
    Feel.light();
    setState(() => _step++);
  }

  Future<void> _finish() async {
    if (_busy) return;
    setState(() => _busy = true);
    final store = context.read<AppStore>();
    final words = _reason.text.trim();
    if (words.isNotEmpty) {
      await store.addReason(
        Reason(kind: ReasonKind.text, body: words, createdAt: store.now),
      );
    }
    if (_trigger case final t?) {
      await store.savePlan(
        IfThenPlan(
          trigger: t,
          ifText: t.ifText,
          thenText: _then ?? t.thenTexts.first,
          updatedAt: store.now,
        ),
      );
    }
    var remind = false;
    if (_remind) {
      try {
        remind = (await Notifications.requestPermission()).granted;
      } catch (_) {
        // Can be turned on later in the settings.
      }
    }
    if (!mounted) return;
    setState(() => _step = _steps);
    Feel.swell(900, .1, .6);
    if (Motion.reduced(context)) {
      _lamp.value = 1;
      await Future<void>.delayed(const Duration(milliseconds: 900));
    } else {
      await _lamp.forward();
    }
    Feel.settle();
    Feel.play(Sfx.lantern);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    await store.begin(
      _s.copyWith(
        quitAt: _stopped == true && _at > store.now ? store.now : _at,
        remindersEnabled: remind,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final intro = _step == 0 || _step == _steps;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (did, _) {
        if (!did && _step > 0 && !_busy) setState(() => _step--);
      },
      child: Scaffold(
        body: Swap(
          alignment: Alignment.topCenter,
          child: intro
              ? KeyedSubtree(key: const ValueKey('intro'), child: _intro())
              : KeyedSubtree(key: ValueKey(_step), child: _form()),
        ),
      ),
    );
  }

  Widget _intro() => Theme(
    data: buildTheme(Palette.night),
    child: Builder(
      builder: (context) => DefaultTextStyle(
        style: Type.body.copyWith(
          color: context.c.text,
          fontFamily: Type.family,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CoastView(
                state: const CoastState(),
                hour: 23,
                horizon: .5,
                weather: _weather,
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000B1722), Color(0xF20B1722)],
                    stops: [0, .5],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Gap.edge),
                child: AnimatedOpacity(
                  opacity: _step == 0 ? 1 : 0,
                  duration: Motion.base,
                  child: IgnorePointer(
                    ignoring: _step != 0,
                    child: Column(
                      children: [
                        const Spacer(),
                        Flexible(
                          flex: 6,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: SingleChildScrollView(
                              reverse: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Semantics(
                                    container: true,
                                    header: true,
                                    child: Text(
                                      tr('Keep the light on'),
                                      style: Type.title.copyWith(fontSize: 38),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    tr(
                                      'A craving is a storm from the sea. It rises, it peaks, and it goes. Keeplight keeps watch with you while you stop smoking.',
                                    ),
                                    style: Type.body.copyWith(fontSize: 17),
                                  ),
                                  const SizedBox(height: 22),
                                  LampButton(
                                    tr('I have a craving now'),
                                    icon: Ic.lighthouse,
                                    onTap: () =>
                                        unawaited(context.push('/sos')),
                                  ),
                                  const SizedBox(height: 10),
                                  SoftButton(
                                    tr('Set up my coast'),
                                    onTap: _next,
                                  ),
                                  TextAction(
                                    tr('I have a backup'),
                                    color: context.c.muted,
                                    onTap: () => unawaited(
                                      context.push('/settings/backup'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _form() {
    final (title, body, ready) = switch (_step) {
      1 => (tr('When does it start?'), _when(), _stopped != null),
      2 => (tr('How much was it?'), _money(), true),
      3 => (tr('One reason, one plan'), _why(), true),
      _ => (tr('Before you begin'), _health(), true),
    };
    return SubPage(
      key: ValueKey(_step),
      title: title,
      onBack: () => setState(() => _step--),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Meter(
            value: _step / (_steps - 1),
            height: 5,
            label: tr('Step {n} of {of}', {'n': _step, 'of': _steps - 1}),
          ),
          LampButton(
            _step == _steps - 1 ? tr('Light the lamp') : tr('Next'),
            onTap: !ready || _busy
                ? null
                : _step == _steps - 1
                ? () => unawaited(_finish())
                : _next,
          ),
        ],
      ),
      children: body,
    );
  }

  List<Widget> _when() => [
    Choices(
      values: const [false, true],
      label: (v) => v ? tr('I have already stopped') : tr('I’m picking a day'),
      selected: _stopped,
      onPick: (v) => setState(() {
        _stopped = v;
        final n = DateTime.now();
        _at = v
            ? n.millisecondsSinceEpoch
            : DateTime(n.year, n.month, n.day + 2, 8).millisecondsSinceEpoch;
      }),
    ),
    const SizedBox(height: 20),
    if (_stopped != null) ...[
      DatePick(
        key: ValueKey(_stopped),
        at: _at,
        past: _stopped!,
        onPick: (v) => setState(() => _at = v),
      ),
      const SizedBox(height: 16),
      Text(
        _stopped!
            ? tr('Roughly is fine. You can change it later.')
            : tr(
                'A few days give you time to prepare. Two weeks is long enough.',
              ),
        style: Type.body.copyWith(color: context.c.muted),
      ),
    ],
  ];

  List<Widget> _money() => [
    Text(
      tr('Only to show what stays in your pocket. You can skip the price.'),
      style: Type.body.copyWith(color: context.c.muted),
    ),
    const SizedBox(height: 16),
    NumberFields(value: _s, onChanged: (s) => setState(() => _s = s)),
  ];

  List<Widget> _why() => [
    Semantics(
      container: true,
      child: TextField(
        controller: _reason,
        style: Type.strong,
        minLines: 1,
        maxLines: 3,
        maxLength: 160,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          hintText: tr('Why are you doing this?'),
          counterText: '',
        ),
      ),
    ),
    Heading(tr('Which moment will be the hardest?')),
    Choices(
      values: Trigger.values,
      label: (t) => t.label,
      icon: (t) => t.icon,
      selected: _trigger,
      onPick: (t) => setState(() {
        _trigger = t;
        _then = t.thenTexts.first;
      }),
    ),
    if (_trigger case final t?) ...[
      const SizedBox(height: 20),
      Text(tr('{when}, I will', {'when': t.ifText}), style: Type.heading),
      const SizedBox(height: 12),
      Choices(
        values: t.thenTexts,
        label: (s) => s,
        selected: _then,
        onPick: (s) => setState(() => _then = s),
      ),
    ],
  ];

  List<Widget> _health() => [
    ...healthNotes(context),
    Text(
      tr('No account, no ads, and nothing leaves this phone.'),
      style: Type.body,
    ),
    const SizedBox(height: 12),
    Rows([
      SwitchRow(
        title: tr('A few quiet reminders'),
        sub: tr('A few a day at most, never at night'),
        icon: Ic.bell,
        value: _remind,
        onChanged: (v) => setState(() => _remind = v),
      ),
    ]),
  ];
}
