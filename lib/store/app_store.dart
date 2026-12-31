import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../content/content.dart';
import '../content/labels.dart';
import '../core/feel.dart';
import '../core/l10n.dart';
import '../db/repository.dart' as repo;
import '../domain/companion.dart';
import '../domain/forecast.dart';
import '../domain/game.dart';
import '../domain/milestones.dart';
import '../domain/reminder_plan.dart';
import '../domain/share.dart';
import '../domain/standing.dart';
import '../domain/time.dart';
import '../domain/timeline.dart';
import '../domain/types.dart';
import '../features/coast/coast.dart';
import '../services/media.dart';
import '../services/native.dart';
import '../services/notifications.dart';

/// Something that was reached and deserves to be shown.
sealed class Moment {
  const Moment();
}

class MilestoneMoment extends Moment {
  const MilestoneMoment(this.milestone);
  final Milestone milestone;
}

class RankMoment extends Moment {
  const RankMoment(this.from, this.to);
  final Rank from, to;
}

class GoalMoment extends Moment {
  const GoalMoment(this.wish);
  final WishItem wish;
}

/// Smaller news: shown as a card on the coast.
class ReturnedMoment extends Moment {
  const ReturnedMoment(this.returned);
  final Returned returned;
}

class StormMoment extends Moment {
  const StormMoment(this.storm);
  final WeeklyStorm storm;
}

/// One round with one tool in an SOS session.
typedef Round = ({SosTool tool, int seconds, Outcome outcome});

/// The app's single source of state. Screens read from it and call its
/// actions; only the store talks to the repository and media files.
class AppStore extends ChangeNotifier {
  bool ready = false;
  Object? error;

  /// Changes only when the app should open somewhere else.
  final gate = ValueNotifier(0);

  Settings settings = defaultSettings;
  List<CravingEvent> events = []; // newest first
  Map<String, MilestoneSelfie> selfies = {};
  List<WishItem> wishes = [];
  Map<String, String> _prefs = {};
  List<QuitSpan> quits = [];
  List<IfThenPlan> plans = [];
  List<Reason> reasons = [];
  List<CheckIn> checkIns = []; // newest first
  List<ToolUse> toolUses = [];
  List<LedgerEntry> ledger = [];
  Map<String, Map<String, int>> _earned = {};
  List<repo.StormRow> _storms = [];

  /// Waiting to be shown, oldest first.
  final moments = Queue<Moment>();

  Timer? _minute;
  Timer? _syncLater;

  bool get onboarded => settings.onboarded;
  int get now => DateTime.now().millisecondsSinceEpoch;

  // ------------------------------------------------------------ start

  Future<void> boot() async {
    try {
      await _load();
      ready = true;
      error = null;
      await _upgrade();
      await _settle(silent: true);
    } catch (e, s) {
      error = e;
      ready = false;
      debugPrint('Could not open the data: $e\n$s');
    }
    gate.value++;
    notifyListeners();
    _minute ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(refresh()),
    );
  }

  Future<void> _load() async {
    final (s, e, f, w, p) = await (
      repo.loadSettings(),
      repo.listEvents(),
      repo.listSelfies(),
      repo.listWishlist(),
      repo.loadPrefs(),
    ).wait;
    final (q, pl, r, c, t) = await (
      repo.listQuits(),
      repo.listPlans(),
      repo.listReasons(),
      repo.listCheckIns(),
      repo.listToolUses(),
    ).wait;
    final (l, ea, st) = await (
      repo.listLedger(),
      repo.loadEarned(),
      repo.listStorms(),
    ).wait;
    settings = s ?? defaultSettings;
    events = [...e]..sort((a, b) => b.at.compareTo(a.at));
    selfies = {for (final x in f) x.milestoneId: x};
    wishes = w;
    _prefs = {...p};
    quits = q;
    plans = pl;
    reasons = r;
    checkIns = [...c]..sort((a, b) => b.at.compareTo(a.at));
    toolUses = t;
    ledger = l;
    _earned = ea;
    _storms = st;
    _applyFeel();
    _forget();
  }

  /// First start after the update to version 3: what the old app showed as
  /// reached stays reached, and past cravings count.
  Future<void> _upgrade() async {
    if (!onboarded || _prefs['v3'] != null) return;
    final t = now;
    for (final m in Milestone.values) {
      if (t - settings.quitAt >= m.offsetMs) {
        await _earn('milestone', m.name, settings.quitAt + m.offsetMs);
      }
    }
    final past = lanterns * XpSource.craving.xp;
    if (past > 0) {
      await _book('welcome', 'v3', math.min(past, 900));
      await _earn('rank', rank.name, t);
    }
    for (final r in newlyReturned(returned, counts)) {
      await _earn('returned', r.name, t);
    }
    await setPref('v3', '1');
  }

  // ------------------------------------------------------- derived state

  Standing? _standing;
  Forecast? _forecast;
  Share? _share;
  int _xp = 0, _coins = 0, _lanterns = 0;

  void _forget() {
    _standing = null;
    _share = null;
    _forecast = null;
    _xp = ledger.fold(0, (n, e) => n + e.xp);
    _coins = ledger.fold(0, (n, e) => n + e.coins);
    _lanterns = events.where((e) => !e.isSlip).length;
  }

  Standing get standing => _standing ??= standingAt(
    settings: settings,
    spans: quits,
    events: events,
    now: now,
    bestDays: int.tryParse(_prefs['bestDays'] ?? '') ?? 0,
  );

  /// How much of the old smoking is gone.
  Share get share => _share ??= shareAt(
    settings: settings,
    spans: quits,
    events: events,
    now: standing.now,
  );

  Phase get phase => standing.phase;
  Forecast get forecast => _forecast ??= makeForecast(events, now);

  /// Cravings ridden out.
  int get lanterns => _lanterns;
  int get xp => _xp;
  int get coins => _coins;
  Rank get rank => Rank.of(_xp);

  Set<Milestone> get milestones => {
    for (final id in _of('milestone').keys) ?Milestone.fromId(id),
  };
  int? milestoneAt(Milestone m) => _of('milestone')[m.name];
  NextMilestone? get next => nextMilestone(milestones, standing.runMs);

  Set<Returned> get returned => {
    for (final id in _of('returned').keys) ?Returned.values.asNameMap()[id],
  };
  Set<String> get lessonsRead => _of('lesson').keys.toSet();
  Set<String> get actionsDone => _of('action').keys.toSet();

  CoastCounts get counts => CoastCounts(
    days: standing.smokeFreeDays,
    lanterns: lanterns,
    lessons: lessonsRead.length,
    checkIns: checkIns.length,
  );

  Map<String, int> _of(String kind) => _earned[kind] ?? const {};

  bool get checkedInToday =>
      checkIns.isNotEmpty && checkIns.first.at >= startOfLocalDay(now);

  int _today(String kind) {
    final day = startOfLocalDay(now);
    return _of(kind).values.where((at) => at >= day).length;
  }

  bool get lessonReadToday => _today('lesson') > 0;

  /// A mist for two days after a slip, thinner every hour.
  double get mist {
    final at = standing.lastSlipAt;
    if (at == null) return 0;
    return (1 - (now - at) / (48 * hourMs)).clamp(0, 1).toDouble();
  }

  CoastState get coast => CoastState(
    days: standing.smokeFreeDays,
    lanterns: lanterns,
    returned: returned,
    mist: (mist * 6).ceil() / 6,
    coast: equipped(ShopSlot.coast),
    house: equipped(ShopSlot.lighthouse),
  );

  /// Every day of the coast since the first quit, for looking back.
  List<CoastDay> coastHistory() => coastDays(
    spans: quits,
    events: events,
    returnedAt: {
      for (final e in _of('returned').entries)
        ?Returned.values.asNameMap()[e.key]: e.value,
    },
    now: now,
    daysNow: standing.smokeFreeDays,
  );

  Trigger? get topTrigger => hardestTrigger(events, now + 1);
  IfThenPlan? planFor(Trigger? t) =>
      plans.where((p) => p.trigger == t).firstOrNull;

  /// The slip of the last two days that was not looked at yet.
  CravingEvent? get openSlip => events
      .where((e) => e.isSlip && e.missing == null && e.at > now - 48 * hourMs)
      .firstOrNull;

  /// The risky window that starts within [minutes], or is open now.
  RiskWindow? riskSoon([int minutes = 90]) {
    final t = DateTime.now();
    for (final w in forecast.windows) {
      final start = DateTime(t.year, t.month, t.day, w.hour);
      final wait = start.difference(t).inMinutes;
      if (wait <= minutes && wait > -120) return w;
    }
    return null;
  }

  // ------------------------------------------------------- preferences

  String? pref(String key) => _prefs[key];
  bool flag(String key, {bool or = true}) => switch (_prefs[key]) {
    null => or,
    final v => v == '1',
  };

  Future<void> setPref(String key, String? value) async {
    await repo.savePref(key, value);
    value == null ? _prefs.remove(key) : _prefs[key] = value;
    _applyFeel();
    notifyListeners();
    if (key.startsWith('r.') || key == 'plainWords') _sync();
  }

  Future<void> setFlag(String key, {required bool on}) =>
      setPref(key, on ? '1' : '0');

  void _applyFeel() {
    Feel.haptics = flag('haptics');
    Feel.sounds = flag('sounds');
    Feel.voice = flag('voice');
  }

  ({String name, String phone})? get contact {
    final phone = _prefs['contact.phone'];
    return phone == null
        ? null
        : (name: _prefs['contact.name'] ?? '', phone: phone);
  }

  Future<void> setContact(({String name, String phone})? c) async {
    await setPref('contact.name', c?.name);
    await setPref('contact.phone', c?.phone);
    await _settle();
  }

  ReminderPrefs get reminders {
    int n(String k, int or) => int.tryParse(_prefs['r.$k'] ?? '') ?? or;
    const d = ReminderPrefs();
    return ReminderPrefs(
      enabled: settings.remindersEnabled,
      perDay: n('perDay', d.perDay),
      perDayFirst72: math.max(
        n('perDay', d.perDay),
        n('first', d.perDayFirst72),
      ),
      quietFrom: n('quietFrom', d.quietFrom),
      quietTo: n('quietTo', d.quietTo),
      checkIn: flag('r.checkIn'),
      lesson: flag('r.lesson'),
      risk: flag('r.risk'),
      milestones: flag('r.milestones'),
    );
  }

  // ------------------------------------------------------------ actions

  Future<void> saveSettings(Settings Function(Settings current) update) async {
    final next = update(settings);
    await repo.saveSettings(next);
    settings = next;
    await _settle();
  }

  /// The end of onboarding.
  Future<void> begin(Settings s) async {
    await repo.saveSettings(s.copyWith(onboarded: true));
    settings = s.copyWith(onboarded: true);
    await repo.saveQuit(QuitSpan(start: s.quitAt));
    quits = await repo.listQuits();
    await setPref('v3', '1');
    await _settle(silent: true);
    gate.value++;
  }

  /// Moves the quit time of the attempt in progress.
  Future<void> moveQuit(int at) async {
    final current = quits.isEmpty
        ? QuitSpan(start: at)
        : QuitSpan(id: quits.last.id, start: at);
    await repo.saveQuit(current);
    quits = await repo.listQuits();
    await saveSettings((s) => s.copyWith(quitAt: at));
  }

  /// A new date after smoking again. Everything before stays.
  Future<void> newQuit(int at) async {
    if (quits.isNotEmpty) {
      final last = quits.last;
      await repo.saveQuit(
        QuitSpan(
          id: last.id,
          start: last.start,
          end: math.max(last.start, math.min(now, at)),
        ),
      );
    }
    await repo.saveQuit(QuitSpan(start: at));
    quits = await repo.listQuits();
    await saveSettings((s) => s.copyWith(quitAt: at));
  }

  Future<CravingEvent> logEvent(CravingEvent input) async {
    final event = input.copyWith(id: await repo.insertEvent(input));
    events = [event, ...events]..sort((a, b) => b.at.compareTo(a.at));
    _forget();
    final source = event.isSlip
        ? XpSource.slip
        : event.source == EventSource.sos
        ? XpSource.session
        : XpSource.craving;
    await award(source, 'event:${event.id}');
    await _settle();
    return event;
  }

  /// Adds what was found out later. A trigger with a word on what helped, or
  /// a debrief, earns once.
  Future<void> updateEvent(CravingEvent e, {bool reflected = false}) async {
    await repo.updateEvent(e);
    events = [for (final x in events) x.id == e.id ? e : x];
    _forget();
    if (reflected) {
      await award(
        e.isSlip ? XpSource.debrief : XpSource.reflection,
        'event:${e.id}',
      );
    }
    await _settle();
  }

  Future<void> removeEvent(int id) async {
    await repo.deleteEvent(id);
    events = events.where((e) => e.id != id).toList();
    _forget();
    await _settle();
  }

  /// Stores an SOS session. Returns the craving, or null if it ended with a
  /// cigarette: then the slip flow logs it, and pays the same.
  Future<CravingEvent?> finishSession({
    required List<Round> rounds,
    required int startedAt,
  }) async {
    if (rounds.isEmpty) return null;
    await repo.insertToolUses([
      for (final r in rounds)
        ToolUse(
          tool: r.tool,
          at: startedAt,
          seconds: r.seconds,
          outcome: r.outcome,
        ),
    ]);
    toolUses = await repo.listToolUses();
    final end = rounds.last.outcome;
    if (end == Outcome.smoked) {
      notifyListeners();
      return null;
    }
    return logEvent(
      CravingEvent(
        type: EventType.resisted,
        at: startedAt,
        cigarettes: 0,
        source: EventSource.sos,
        outcome: end,
      ),
    );
  }

  Future<void> practised() async {
    await award(XpSource.practice, _dayRef);
    await _settle();
  }

  Future<void> checkIn(CheckIn c) async {
    await repo.insertCheckIn(c);
    checkIns = [c, ...checkIns];
    await award(XpSource.checkIn, _dayRef);
    await _settle();
  }

  Future<void> readLesson(String id) async {
    if (lessonsRead.contains(id)) return;
    await _earn('lesson', id, now);
    await award(XpSource.lesson, id);
    await _settle();
  }

  Future<void> doAction(String id) async {
    if (actionsDone.contains(id)) return;
    await _earn('action', id, now);
    await award(XpSource.action, id);
    await _settle();
  }

  Future<void> savePlan(IfThenPlan p) async {
    await repo.savePlan(p);
    plans = await repo.listPlans();
    await award(XpSource.plan, '$_dayRef:${p.trigger.id}');
    await _settle();
  }

  Future<void> removePlan(int id) async {
    await repo.deletePlan(id);
    plans = plans.where((p) => p.id != id).toList();
    await _settle();
  }

  Future<void> addReason(Reason r) async {
    await repo.insertReason(r);
    reasons = await repo.listReasons();
    await _settle();
  }

  Future<void> removeReason(Reason r) async {
    await repo.deleteReason(r.id!);
    Media.deleteDocumentFile(r.path);
    reasons = reasons.where((x) => x.id != r.id).toList();
    await _settle();
  }

  Future<void> setVoiceNote(String? path) async {
    final old = settings.voiceNotePath;
    await saveSettings((s) => s.copyWith(voiceNotePath: path));
    if (old != null && old != path) Media.deleteDocumentFile(old);
  }

  Future<void> setSelfie(MilestoneSelfie selfie) async {
    final previous = selfies[selfie.milestoneId];
    await repo.upsertSelfie(selfie);
    // The old file goes only after the database points at the new one.
    if (previous != null && previous.path != selfie.path) {
      Media.deleteDocumentFile(previous.path);
    }
    selfies = {...selfies, selfie.milestoneId: selfie};
    notifyListeners();
  }

  Future<void> removeSelfie(String milestoneId) async {
    final previous = selfies[milestoneId];
    await repo.deleteSelfie(milestoneId);
    if (previous != null) Media.deleteDocumentFile(previous.path);
    selfies = {...selfies}..remove(milestoneId);
    notifyListeners();
  }

  // -------------------------------------------------------------- money

  /// What is being saved for: the cheapest goal that is not reached.
  WishItem? get goal => wishes.where((w) => w.reachedAt == null).firstOrNull;

  Future<void> addWish(String title, double price) async {
    await repo.addWishItem(title, price);
    wishes = await repo.listWishlist();
    await _settle();
  }

  Future<void> removeWish(int id) async {
    await repo.deleteWishItem(id);
    wishes = wishes.where((w) => w.id != id).toList();
    notifyListeners();
  }

  // --------------------------------------------------------------- game

  int get _day => startOfLocalDay(now);
  String get _dayRef {
    final d = DateTime.fromMillisecondsSinceEpoch(_day);
    return '${d.year}-${d.month}-${d.day}';
  }

  /// Pays once per [ref], within the daily limits. Returns the XP given.
  Future<int> award(XpSource source, String ref) async {
    if (ledger.any((e) => e.source == source.name && e.ref == ref)) return 0;
    final xp = grantedXp(source, ledger, now);
    if (xp > 0) await _book(source.name, ref, xp);
    return xp;
  }

  Future<void> _book(String source, String ref, int xp, [int? coins]) async {
    final e = LedgerEntry(
      at: now,
      source: source,
      ref: ref,
      xp: xp,
      coins: coins ?? coinsFor(xp),
    );
    await repo.insertLedger(e);
    ledger = [...ledger, e];
    _forget();
  }

  Future<void> _earn(String kind, String id, int at) async {
    await repo.insertEarned(kind, id, at);
    _earned = {
      ..._earned,
      kind: {id: at, ..._of(kind)},
    };
  }

  /// Today's three, chosen once a day so they do not change under the finger.
  List<Quest> get quests {
    final saved = (_prefs['quests'] ?? '').split('|');
    if (saved.first != _dayRef) return const [];
    return [
      for (final n in saved.last.split(',')) ?Quest.values.asNameMap()[n],
    ];
  }

  bool questDone(Quest q) => _of('quest').containsKey('$_dayRef:${q.name}');

  Future<void> doQuest(Quest q) async {
    if (questDone(q)) return;
    await _earn('quest', '$_dayRef:${q.name}', now);
    await award(XpSource.quest, '$_dayRef:${q.name}');
    await _settle();
  }

  bool _seen(Quest q) => switch (q) {
    Quest.checkIn => checkedInToday,
    Quest.lesson => lessonReadToday,
    Quest.practice => ledger.any(
      (e) => e.source == XpSource.practice.name && e.ref == _dayRef,
    ),
    Quest.reason => reasons.any((r) => r.createdAt >= _day),
    Quest.planForTrigger => plans.any((p) => p.updatedAt >= _day),
    Quest.voiceNote => settings.voiceNotePath != null,
    Quest.contact => contact != null,
    Quest.moneyGoal => wishes.isNotEmpty,
    _ => false,
  };

  Future<void> _pickQuests() async {
    if (quests.isNotEmpty) return;
    final top = topTrigger;
    final picked = questsFor(
      day: _day,
      phase: phase,
      doneForever: {
        for (final q in Quest.values)
          if (q.once && _seen(q)) q,
        if (Content.lessons.every((l) => lessonsRead.contains(l.id)))
          Quest.lesson,
      },
      topTrigger: top,
      hasPlanForTop: planFor(top) != null,
    );
    final value = '$_dayRef|${picked.map((q) => q.name).join(',')}';
    await repo.savePref('quests', value);
    _prefs['quests'] = value;
  }

  /// The storm of this week.
  WeeklyStorm? get storm {
    final row = _storms.firstOrNull;
    if (row == null || row.weekStart != startOfLocalWeek(now)) return null;
    return _stormOf(row);
  }

  WeeklyStorm _stormOf(repo.StormRow row) => WeeklyStorm(
    weekStart: row.weekStart,
    trigger: row.trigger,
    strength: row.strength,
    hits: row.brokenAt != null
        ? row.strength
        : stormHits(
            weekStart: row.weekStart,
            trigger: row.trigger,
            events: events,
            plans: plans,
          ),
  );

  int get stormsBroken => _storms.where((s) => s.brokenAt != null).length;

  bool owns(ShopItem i) => i.price == 0 || _of('shop').containsKey(i.name);
  ShopItem equipped(ShopSlot slot) {
    final saved = ShopItem.values.asNameMap()[_prefs['wear.${slot.name}']];
    return saved != null && saved.slot == slot && owns(saved)
        ? saved
        : ShopItem.values.firstWhere((i) => i.slot == slot);
  }

  Future<bool> buy(ShopItem i) async {
    if (owns(i) || coins < i.price) return false;
    await _book('shop', i.name, 0, -i.price);
    await _earn('shop', i.name, now);
    await equip(i);
    return true;
  }

  Future<void> equip(ShopItem i) => setPref('wear.${i.slot.name}', i.name);

  // --------------------------------------------------------------- Gale

  String? _line;
  int _lineAt = 0;

  /// One sentence about something real. Changes at most every three hours,
  /// or when [fresh] news arrives.
  String? get galeLine => flag('gale') ? _line : null;

  Future<void> _speak({bool fresh = false}) async {
    if (!onboarded || Content.gale.isEmpty) return;
    if (!fresh && _line != null && now - _lineAt < 3 * hourMs) return;
    final s = standing;
    final h = DateTime.now().hour;
    final risk = riskSoon();
    final top = topTrigger;
    final plan = planFor(top) ?? plans.firstOrNull;
    final g = goal;
    final animal = _of('returned').entries
        .where((e) => e.value > now - dayMs)
        .firstOrNull;
    final last = events.firstOrNull;
    final args = <String, Object>{
      'days': number(
        s.started
            ? s.smokeFreeDays
            : ((s.quitAt - now) / dayMs).ceil().clamp(1, 999),
      ),
      'lanterns': number(lanterns),
      if (risk != null) 'hour': hourText(risk.hour),
      if (top != null) 'trigger': top.label,
      if (plan != null)
        'plan': '${plan.ifText}, ${tr('I will')} ${plan.thenText}',
      if (g != null) 'goal': g.title,
      if (g != null) 'percent': '${(100 * s.moneySaved / g.price).floor()}%',
      if (animal != null) 'animal': Returned.values.byName(animal.key).label,
    };
    final id = pickLine(
      lines: [for (final l in Content.gale) (id: l.id, when: l.when)],
      truths: [
        if (s.lastSlipAt != null && now - s.lastSlipAt! < 36 * hourMs) 'slip',
        if (last != null && !last.isSlip && now - last.at < 2 * hourMs) 'wave',
        if (risk != null) 'risk',
        if (animal != null) 'animal',
        if (!s.started && s.quitAt - now > dayMs) 'before',
        if (s.phase == Phase.first72) 'first72',
        if (checkedInToday && now - checkIns.first.at < 3 * hourMs) 'checked',
        if (now ~/ (3 * hourMs) % 3 == 0) ...[
          if (plan != null) 'plan',
          if (g != null && s.moneySaved > g.price * .05) 'goal',
          if (top != null) 'trigger',
          if (lanterns > 4) 'lanterns',
        ],
        if (now ~/ (3 * hourMs) % 3 == 1) ...[
          if (s.smokeFreeDays > 3) 'days',
          if (s.phase == Phase.weeks) 'weeks',
          if (s.phase == Phase.after) 'afterPhase',
        ],
        h < 5 || h >= 22
            ? 'night'
            : h < 11
            ? 'morning'
            : h < 18
            ? 'afternoon'
            : 'evening',
        'any',
      ],
      said: {for (final e in _of('line').entries) e.key: e.value},
      now: now,
    );
    _lineAt = now;
    _line = id == null
        ? null
        : fill(Content.gale.firstWhere((l) => l.id == id).text, args);
    if (id != null) {
      // The time must move forward, so this row is replaced, not kept.
      await repo.replaceEarned('line', id, now);
      _earned = {
        ..._earned,
        'line': {..._of('line'), id: now},
      };
    }
  }

  // ------------------------------------------------------------- settle

  /// Called when time passes or the app comes back.
  Future<void> refresh() async {
    if (!ready) return;
    _standing = null;
    _share = null;
    _forecast = null;
    await _settle();
  }

  bool _settling = false;

  /// Looks at what was reached since the last time, stores it, and queues it
  /// to be shown. [silent] stores without showing.
  Future<void> _settle({bool silent = false}) async {
    if (!onboarded || _settling) {
      notifyListeners();
      return;
    }
    _settling = true;
    try {
      _standing = null;
      _share = null;
      var news = false;
      void show(Moment m) {
        news = true;
        if (!silent) moments.add(m);
      }

      final s = standing;
      if (s.smokeFreeDays > (int.tryParse(_prefs['bestDays'] ?? '') ?? 0)) {
        _prefs['bestDays'] = '${s.smokeFreeDays}';
        await repo.savePref('bestDays', _prefs['bestDays']);
      }
      if (s.started) {
        final reached = newlyReached(milestones, s.runMs);
        for (final m in reached) {
          // The day the body got there, not the day the app was opened.
          await _earn(
            'milestone',
            m.name,
            firstReached(
              quitAt: s.quitAt,
              slips: [
                for (final e in events)
                  if (e.isSlip) e.at,
              ],
              offsetMs: m.offsetMs,
              now: now,
            ),
          );
        }
        // After a long pause only the furthest one is celebrated.
        if (reached.isNotEmpty) show(MilestoneMoment(reached.last));
      }
      for (final w in wishes) {
        if (w.reachedAt != null || s.moneySaved < w.price) continue;
        await repo.markWishReached(w.id, now);
        show(GoalMoment(w));
      }
      wishes = await repo.listWishlist();

      await _pickQuests();
      for (final q in quests) {
        if (questDone(q) || !_seen(q)) continue;
        await _earn('quest', '$_dayRef:${q.name}', now);
        await award(XpSource.quest, '$_dayRef:${q.name}');
      }

      final week = startOfLocalWeek(now);
      if (_storms.firstOrNull?.weekStart != week) {
        final n = newStorm(events, week);
        await repo.saveStorm((
          weekStart: week,
          trigger: n.trigger,
          strength: n.strength,
          brokenAt: null,
        ));
        _storms = await repo.listStorms();
      }
      final row = _storms.first;
      if (row.brokenAt == null && _stormOf(row).broken) {
        await repo.saveStorm((
          weekStart: row.weekStart,
          trigger: row.trigger,
          strength: row.strength,
          brokenAt: now,
        ));
        _storms = await repo.listStorms();
        await award(XpSource.storm, '$week');
        show(StormMoment(_stormOf(_storms.first)));
      }

      for (final r in newlyReturned(returned, counts)) {
        await _earn('returned', r.name, now);
        show(ReturnedMoment(r));
      }

      final shown = _of('rank').keys
          .map((n) => Rank.values.asNameMap()[n]?.index ?? 0)
          .fold(0, math.max);
      if (rank.index > shown) {
        await _earn('rank', rank.name, now);
        show(RankMoment(Rank.values[shown], rank));
      }
      await _speak(fresh: news);
    } finally {
      _settling = false;
    }
    notifyListeners();
    _sync();
  }

  // ------------------------------------------------------------ outside

  /// Reminders and widgets follow a moment later, so a burst of changes is
  /// one update.
  void _sync() {
    _syncLater?.cancel();
    _syncLater = Timer(const Duration(milliseconds: 1200), () async {
      final s = standing;
      await Native.widget(
        days: s.smokeFreeDays,
        lanterns: lanterns,
        quitAt: s.quitAt,
        clear: coast.clear,
      );
      try {
        await Notifications.replaceAll(notices());
      } catch (_) {
        // Reminders are best effort; the app never waits for them.
      }
    });
  }

  /// The reminders for the next days, in words. Unless the user allows it,
  /// nothing on the lock screen gives away what the app is for.
  List<Notice> notices() {
    final s = standing;
    final plain = flag('plainWords', or: false);
    final list = planReminders(
      prefs: reminders,
      standing: s,
      forecast: forecast,
      ownWindows: settings.dangerWindows,
      nextMilestoneAt: milestoneTime(next?.milestone.offsetMs, s),
      now: DateTime.now(),
      checkedInToday: checkedInToday,
      lessonDoneToday: lessonReadToday,
    );
    return [
      for (final r in list)
        () {
          final (title, body, route) = switch (r.kind) {
            ReminderKind.milestone => (
              tr('The beam has stopped somewhere new'),
              plain && next != null
                  ? tr('{when} smoke-free. Come and look.', {
                      'when': Content.milestones[next!.milestone]!.when,
                    })
                  : tr('Come and look.'),
              '/journey',
            ),
            ReminderKind.quitDay => (
              tr('Today is the day'),
              plain
                  ? tr('Your smoke-free time starts now. The light is on.')
                  : tr('Your plan is ready, and the light is on.'),
              '/',
            ),
            ReminderKind.risk => (
              r.label ??
                  tr('Around {hour}', {'hour': hourText(r.window!.hour)}),
              () {
                final plan = planFor(r.window?.trigger);
                if (plain && plan != null) {
                  return '${plan.ifText}, ${tr('I will')} ${plan.thenText}.';
                }
                return plain
                    ? tr(
                        'Cravings often come about now. You can be ready first.',
                      )
                    : tr('A good moment to get ready. One minute is enough.');
              }(),
              '/sos',
            ),
            ReminderKind.checkIn => (
              tr('How is it going?'),
              tr('One tap to say how you are.'),
              '/checkin',
            ),
            ReminderKind.lesson => (
              tr('Two minutes to read'),
              tr('Today’s lesson is ready.'),
              '/lessons',
            ),
            ReminderKind.weekly => (
              tr('Your week, in a minute'),
              tr('A short look back and one plan for the next one.'),
              '/week',
            ),
          };
          return Notice(at: r.at, title: title, body: body, route: route);
        }(),
    ];
  }

  // -------------------------------------------------------- danger zone

  /// After a restore: everything is read again.
  Future<void> reload() async {
    moments.clear();
    _line = null;
    await boot();
  }

  Future<void> resetAll() async {
    await repo.resetAllData();
    for (final f in ['voice', 'selfies', 'reasons']) {
      Media.deleteDocumentFolder(f);
    }
    await reload();
    _sync();
  }

  @override
  void dispose() {
    _minute?.cancel();
    _syncLater?.cancel();
    gate.dispose();
    super.dispose();
  }
}
