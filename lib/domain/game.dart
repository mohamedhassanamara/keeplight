import 'dart:math' as math;

import 'standing.dart';
import 'time.dart';
import 'types.dart';

// ---------------------------------------------------------------- XP

/// What earns XP. Coping, learning and honesty; never a perfect record.
enum XpSource {
  /// An SOS session that ended without smoking.
  session(25, episode: true),

  /// A craving logged without SOS.
  craving(10, episode: true),

  /// "What helped, and what changes?" after such a craving.
  reflection(15, episode: true),

  /// A slip logged honestly: the same as a craving.
  slip(10, episode: true, perDay: 1),

  /// The debrief after it: the same as a reflection.
  debrief(15, episode: true, perDay: 1),

  practice(10, perDay: 1),
  checkIn(10, perDay: 1),
  lesson(15, perDay: 2),
  action(10, perDay: 2),
  plan(10, perDay: 3),
  quest(10, perDay: 3),
  storm(50);

  const XpSource(this.xp, {this.episode = false, this.perDay = 99});
  final int xp;

  /// Cravings and slips share one daily limit, [episodeXpPerDay], so neither
  /// more sessions nor more cigarettes can earn more than three good rounds.
  final bool episode;
  final int perDay;
}

const episodeXpPerDay = 75;

class LedgerEntry {
  const LedgerEntry({
    required this.at,
    required this.source,
    required this.ref,
    required this.xp,
    required this.coins,
  });
  final int at;

  /// An [XpSource] name, or "shop".
  final String source;

  /// Makes the entry unique, so nothing is paid twice.
  final String ref;
  final int xp;
  final int coins;
}

/// XP for [source] now, after today's limits.
int grantedXp(XpSource source, List<LedgerEntry> ledger, int now) {
  final day = startOfLocalDay(now);
  final today = ledger.where((e) => e.at >= day && e.xp > 0);
  if (today.where((e) => e.source == source.name).length >= source.perDay) {
    return 0;
  }
  if (!source.episode) return source.xp;
  final used = today
      .where((e) => XpSource.values.asNameMap()[e.source]?.episode ?? false)
      .fold<int>(0, (n, e) => n + e.xp);
  return math.max(0, math.min(source.xp, episodeXpPerDay - used));
}

int coinsFor(int xp) => (xp / 2).ceil();

// ---------------------------------------------------------------- Ranks

/// The keeper's ranks. XP is never taken away, so a rank never drops.
enum Rank {
  watcher(0),
  lampHand(150),
  mate(450),
  keeper(1000),
  fogWarden(1900),
  stormWarden(3200),
  harbourMaster(5200),
  coastKeeper(8000);

  const Rank(this.xp);
  final int xp;

  static Rank of(int xp) => values.lastWhere((r) => xp >= r.xp);
  Rank? get next => index + 1 < values.length ? values[index + 1] : null;
}

// ---------------------------------------------------------------- Quests

enum Quest {
  checkIn(auto: true),
  lesson(auto: true),
  practice(auto: true),
  reason(auto: true),
  planForTrigger(auto: true),
  voiceNote(auto: true, once: true),
  contact(auto: true, once: true),
  moneyGoal(auto: true, once: true),
  water(),
  walk(),
  otherRoute(),
  tellSomeone(),
  keepHandsBusy(),
  fiveQuietMinutes(),
  thankYourself(),
  planTheEvening();

  const Quest({this.auto = false, this.once = false});

  /// The app sees it done; the others are ticked by hand.
  final bool auto;

  /// Offered only until it has been done once.
  final bool once;
}

/// Three small quests for [day]: one to prepare, one for the user's real
/// trigger, one for the body. The same all day.
List<Quest> questsFor({
  required int day,
  required Phase phase,
  required Set<Quest> doneForever,
  required Trigger? topTrigger,
  required bool hasPlanForTop,
}) {
  final random = math.Random(day ~/ hourMs);
  Quest pick(List<Quest> from, List<Quest> not) {
    final left = [
      for (final q in from)
        if (!not.contains(q) && !doneForever.contains(q)) q,
    ];
    return left[random.nextInt(left.length)];
  }

  final prepare = switch (phase) {
    Phase.before => [
      Quest.voiceNote,
      Quest.contact,
      Quest.reason,
      Quest.moneyGoal,
      Quest.practice,
    ],
    Phase.first72 => [Quest.checkIn, Quest.practice],
    Phase.weeks => [Quest.lesson, Quest.checkIn],
    Phase.after => [Quest.checkIn, Quest.practice, Quest.reason],
  };
  final trigger = topTrigger != null && !hasPlanForTop
      ? [Quest.planForTrigger]
      : switch (topTrigger) {
          Trigger.coffee ||
          Trigger.afterMeal ||
          Trigger.workBreak => [Quest.otherRoute, Quest.keepHandsBusy],
          Trigger.alcohol ||
          Trigger.social => [Quest.planTheEvening, Quest.tellSomeone],
          Trigger.stress => [Quest.fiveQuietMinutes, Quest.practice],
          Trigger.boredom => [Quest.keepHandsBusy, Quest.walk],
          _ => [Quest.planForTrigger, Quest.tellSomeone],
        };
  const body = [
    Quest.water,
    Quest.walk,
    Quest.fiveQuietMinutes,
    Quest.thankYourself,
  ];

  final a = pick([...prepare, Quest.practice], const []);
  final b = pick([...trigger, Quest.tellSomeone], [a]);
  final c = pick(body, [a, b]);
  return [a, b, c];
}

// ---------------------------------------------------------------- Weekly Storm

/// A storm built from the trigger that was hardest lately. Every craving with
/// that trigger that is ridden out weakens it. If it is still there on Sunday,
/// it moves on by itself.
class WeeklyStorm {
  const WeeklyStorm({
    required this.weekStart,
    required this.trigger,
    required this.strength,
    required this.hits,
  });
  final int weekStart;
  final Trigger? trigger; // null: not enough known yet, everything counts
  final int strength;
  final int hits;

  bool get broken => hits >= strength;
  double get left => (1 - hits / strength).clamp(0, 1).toDouble();
}

/// The trigger of the last 14 days before [weekStart] that weighed the most.
Trigger? hardestTrigger(List<CravingEvent> events, int until) {
  final weight = <Trigger, int>{};
  for (final e in events) {
    if (e.at >= until || e.at < until - 14 * dayMs) continue;
    final t = e.trigger;
    if (t == null || t == Trigger.other) continue;
    weight[t] = (weight[t] ?? 0) + (e.isSlip ? 5 : e.intensity ?? 3);
  }
  Trigger? best;
  for (final e in weight.entries) {
    if (best == null || e.value > weight[best]!) best = e.key;
  }
  return best;
}

({Trigger? trigger, int strength}) newStorm(
  List<CravingEvent> events,
  int weekStart,
) {
  final trigger = hardestTrigger(events, weekStart);
  final lastWeek = events
      .where(
        (e) =>
            e.at < weekStart &&
            e.at >= weekStart - 7 * dayMs &&
            e.trigger == trigger,
      )
      .length;
  return (
    trigger: trigger,
    strength: trigger == null ? 3 : lastWeek.clamp(3, 6),
  );
}

/// Cravings ridden out this week against this storm, plus one for a plan
/// written for it. Slips take nothing away.
int stormHits({
  required int weekStart,
  required Trigger? trigger,
  required List<CravingEvent> events,
  required List<IfThenPlan> plans,
}) {
  final end = nextLocalDay(weekStart + 6 * dayMs + 2 * hourMs);
  final coped = events.where(
    (e) =>
        !e.isSlip &&
        e.at >= weekStart &&
        e.at < end &&
        (trigger == null || e.trigger == trigger),
  );
  final planned = plans.any(
    (p) =>
        p.updatedAt >= weekStart &&
        p.updatedAt < end &&
        (trigger == null || p.trigger == trigger),
  );
  return coped.length + (planned ? 1 : 0);
}

// ---------------------------------------------------------------- Collection

enum Need { days, lanterns, lessons, checkIns }

/// What comes back to the coast, and what brings it. Nothing leaves again.
enum Returned {
  grass(Need.days, 1),
  crab(Need.lanterns, 1),
  gulls(Need.days, 3),
  thrift(Need.lessons, 3),
  dinghy(Need.checkIns, 3),
  starfish(Need.lanterns, 10),
  poppies(Need.days, 14),
  heron(Need.lessons, 10),
  seal(Need.days, 28),
  sailboat(Need.lanterns, 25),
  pine(Need.checkIns, 21),
  turtle(Need.lessons, 20),
  dolphins(Need.days, 60),
  trawler(Need.lanterns, 60),
  whale(Need.days, 90),
  tallShip(Need.days, 180);

  const Returned(this.need, this.amount);
  final Need need;
  final int amount;
}

class CoastCounts {
  const CoastCounts({
    this.days = 0,
    this.lanterns = 0,
    this.lessons = 0,
    this.checkIns = 0,
  });
  final int days;
  final int lanterns;
  final int lessons;
  final int checkIns;

  int of(Need n) => switch (n) {
    Need.days => days,
    Need.lanterns => lanterns,
    Need.lessons => lessons,
    Need.checkIns => checkIns,
  };
}

List<Returned> newlyReturned(Set<Returned> have, CoastCounts c) => [
  for (final r in Returned.values)
    if (!have.contains(r) && c.of(r.need) >= r.amount) r,
];

// ---------------------------------------------------------------- Shop

enum ShopSlot { coast, lighthouse, outfit, frame }

/// Bought with coins only. Nothing here helps with a craving, so nothing that
/// helps is ever for sale.
enum ShopItem {
  coastHome(ShopSlot.coast, 0),
  coastNorth(ShopSlot.coast, 220),
  coastSouth(ShopSlot.coast, 260),
  coastWinter(ShopSlot.coast, 300),
  houseClassic(ShopSlot.lighthouse, 0),
  houseStriped(ShopSlot.lighthouse, 120),
  houseStone(ShopSlot.lighthouse, 180),
  houseIron(ShopSlot.lighthouse, 240),
  outfitNone(ShopSlot.outfit, 0),
  outfitScarf(ShopSlot.outfit, 60),
  outfitRainHat(ShopSlot.outfit, 90),
  outfitCap(ShopSlot.outfit, 140),
  outfitFlower(ShopSlot.outfit, 80),
  frameNone(ShopSlot.frame, 0),
  frameRope(ShopSlot.frame, 70),
  frameShell(ShopSlot.frame, 130),
  frameKelp(ShopSlot.frame, 160);

  const ShopItem(this.slot, this.price);
  final ShopSlot slot;
  final int price;
}

// ---------------------------------------------------------------- What helps

/// How often a craving was over or weaker after a tool. Shown only after
/// [minUses] uses, so one lucky round is not called a pattern.
class ToolRecord {
  const ToolRecord(this.tool, this.uses, this.helped);
  static const minUses = 5;
  final SosTool tool;
  final int uses;
  final int helped;
  bool get known => uses >= minUses;
  double get rate => uses == 0 ? 0 : helped / uses;
}

List<ToolRecord> toolRecords(List<ToolUse> uses) => [
  for (final t in SosTool.values)
    () {
      final mine = uses.where((u) => u.tool == t && u.seconds >= 20);
      return ToolRecord(
        t,
        mine.length,
        mine
            .where(
              (u) => u.outcome == Outcome.passed || u.outcome == Outcome.weaker,
            )
            .length,
      );
    }(),
];

/// Tools in the order to offer them: those that tend to work for this person
/// first, then the usual order.
List<SosTool> toolOrder(List<ToolUse> uses) {
  final records = {for (final r in toolRecords(uses)) r.tool: r};
  double score(SosTool t) {
    final r = records[t]!;
    return r.known && r.rate >= .5 ? r.rate : 0;
  }

  return [...SosTool.values]..sort((a, b) {
    final byScore = score(b).compareTo(score(a));
    return byScore != 0 ? byScore : a.index.compareTo(b.index);
  });
}
