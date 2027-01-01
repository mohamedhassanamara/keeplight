import 'package:flutter/widgets.dart' show IconData;
import 'package:intl/intl.dart';

import '../core/icons.dart';
import '../core/l10n.dart';
import '../domain/forecast.dart';
import '../domain/game.dart';
import '../domain/time.dart';
import '../domain/types.dart';

/// Names for everything the rules only know by an id.
extension TriggerText on Trigger {
  String get label => switch (this) {
    Trigger.stress => tr('Stress'),
    Trigger.coffee => tr('Coffee'),
    Trigger.afterMeal => tr('After a meal'),
    Trigger.alcohol => tr('Alcohol'),
    Trigger.social => tr('With others'),
    Trigger.boredom => tr('Boredom'),
    Trigger.workBreak => tr('Work break'),
    Trigger.other => tr('Something else'),
  };

  /// In the middle of a sentence: "came with …".
  String get inText => switch (this) {
    Trigger.stress => tr('stress'),
    Trigger.coffee => tr('coffee'),
    Trigger.afterMeal => tr('a meal'),
    Trigger.alcohol => tr('alcohol'),
    Trigger.social => tr('company'),
    Trigger.boredom => tr('boredom'),
    Trigger.workBreak => tr('a work break'),
    Trigger.other => tr('something else'),
  };

  IconData get icon => switch (this) {
    Trigger.stress => Ic.stress,
    Trigger.coffee => Ic.coffee,
    Trigger.afterMeal => Ic.meal,
    Trigger.alcohol => Ic.alcohol,
    Trigger.social => Ic.social,
    Trigger.boredom => Ic.boredom,
    Trigger.workBreak => Ic.work,
    Trigger.other => Ic.other,
  };

  /// Suggestions for "If…".
  String get ifText => switch (this) {
    Trigger.stress => tr('If I get tense'),
    Trigger.coffee => tr('If I have a coffee'),
    Trigger.afterMeal => tr('If I finish a meal'),
    Trigger.alcohol => tr('If I have a drink'),
    Trigger.social => tr('If someone offers me one'),
    Trigger.boredom => tr('If I have nothing to do'),
    Trigger.workBreak => tr('If I take a break at work'),
    Trigger.other => tr('If it gets hard'),
  };

  /// Suggestions for "I will…".
  List<String> get thenTexts => switch (this) {
    Trigger.stress => [
      tr('breathe out slowly ten times'),
      tr('walk around the block'),
      tr('call someone who listens'),
    ],
    Trigger.coffee => [
      tr('drink it in another place'),
      tr('hold the cup with both hands'),
      tr('have tea this week'),
    ],
    Trigger.afterMeal => [
      tr('stand up and clear the table'),
      tr('brush my teeth straight away'),
      tr('walk to the corner and back'),
    ],
    Trigger.alcohol => [
      tr('order water after every glass'),
      tr('stay inside with my drink'),
      tr('go home before it gets late'),
    ],
    Trigger.social => [
      tr('say “No thanks, I don’t smoke”'),
      tr('ask them a question'),
      tr('keep something in my hand'),
    ],
    Trigger.boredom => [
      tr('open my list of tiny things'),
      tr('go up and down the stairs'),
      tr('message a friend'),
    ],
    Trigger.workBreak => [
      tr('take my break somewhere else'),
      tr('walk one floor up and back'),
      tr('bring something crunchy'),
    ],
    Trigger.other => [
      tr('press the lamp and wait three minutes'),
      tr('leave the room'),
      tr('drink a glass of water'),
    ],
  };
}

extension WindowText on DangerWindow {
  String get text => switch (id) {
    'morning_coffee' => tr('Morning coffee'),
    'work_break' => tr('Work break'),
    'after_lunch' => tr('After lunch'),
    'after_dinner' => tr('After dinner'),
    'evening_drink' => tr('Evening drink'),
    _ => label,
  };
}

extension PlaceText on Place {
  String get label => switch (this) {
    Place.home => tr('Home'),
    Place.work => tr('Work'),
    Place.outside => tr('Outside'),
    Place.car => tr('Car'),
    Place.bar => tr('Café or bar'),
    Place.friends => tr('At friends’'),
  };
  IconData get icon => switch (this) {
    Place.home => Ic.home,
    Place.work => Ic.work,
    Place.outside => Ic.outside,
    Place.car => Ic.car,
    Place.bar => Ic.alcohol,
    Place.friends => Ic.sofa,
  };
}

extension MissingText on Countermeasure {
  String get label => switch (this) {
    Countermeasure.sosSession => tr('Three minutes with SOS'),
    Countermeasure.gumOrSnack => tr('Gum or a snack'),
    Countermeasure.water => tr('A glass of water'),
    Countermeasure.walk => tr('A short walk'),
    Countermeasure.leaveSituation => tr('Leaving the place'),
    Countermeasure.callSomeone => tr('Someone to call'),
    Countermeasure.nothingPlanned => tr('A plan'),
    Countermeasure.other => tr('Something else'),
  };

  /// The same thing as the second half of a plan.
  String get thenText => switch (this) {
    Countermeasure.sosSession => tr('press the lamp and wait three minutes'),
    Countermeasure.gumOrSnack => tr('chew something'),
    Countermeasure.water => tr('drink a glass of water'),
    Countermeasure.walk => tr('take a short walk'),
    Countermeasure.leaveSituation => tr('leave for five minutes'),
    Countermeasure.callSomeone => tr('call someone'),
    Countermeasure.nothingPlanned || Countermeasure.other => '',
  };
}

extension ToolText on SosTool {
  String get label => switch (this) {
    SosTool.breathe => tr('Breathe'),
    SosTool.notice => tr('Notice it'),
    SosTool.focus => tr('Flags'),
    SosTool.bubbles => tr('Foam'),
    SosTool.sand => tr('Sand'),
    SosTool.glass => tr('Window'),
    SosTool.stars => tr('Stars'),
    SosTool.stones => tr('Stones'),
    SosTool.turn => tr('Lamp'),
    SosTool.pairs => tr('Pairs'),
    SosTool.lanterns => tr('Lanterns'),
    SosTool.move => tr('Move'),
    SosTool.voice => tr('My voice'),
    SosTool.reasons => tr('My reasons'),
    SosTool.call => tr('Call'),
  };
  IconData get icon => switch (this) {
    SosTool.breathe => Ic.breathe,
    SosTool.notice => Ic.notice,
    SosTool.focus => Ic.flag,
    SosTool.bubbles => Ic.bubbles,
    SosTool.sand => Ic.sand,
    SosTool.glass => Ic.window,
    SosTool.stars => Ic.stars,
    SosTool.stones => Ic.stones,
    SosTool.turn => Ic.turn,
    SosTool.pairs => Ic.pairs,
    SosTool.lanterns => Ic.focus,
    SosTool.move => Ic.move,
    SosTool.voice => Ic.voice,
    SosTool.reasons => Ic.reasons,
    SosTool.call => Ic.call,
  };
}

extension OutcomeText on Outcome {
  String get label => switch (this) {
    Outcome.passed => tr('It passed'),
    Outcome.weaker => tr('It’s weaker'),
    Outcome.strong => tr('Still strong'),
    Outcome.smoked => tr('I smoked'),
  };
}

extension RankText on Rank {
  String get label => switch (this) {
    Rank.watcher => tr('Watcher'),
    Rank.lampHand => tr('Lamp hand'),
    Rank.mate => tr('Keeper’s mate'),
    Rank.keeper => tr('Keeper of the light'),
    Rank.fogWarden => tr('Fog warden'),
    Rank.stormWarden => tr('Storm warden'),
    Rank.harbourMaster => tr('Harbour master'),
    Rank.coastKeeper => tr('Keeper of the coast'),
  };
  String get about => switch (this) {
    Rank.watcher => tr('You looked at the sea and stayed.'),
    Rank.lampHand => tr('You know how to trim the wick.'),
    Rank.mate => tr('You take night watches of your own.'),
    Rank.keeper => tr('The lamp is in your hands now.'),
    Rank.fogWarden => tr('You find the way when others see nothing.'),
    Rank.stormWarden => tr('You have watched many fronts go by.'),
    Rank.harbourMaster => tr('Boats set their course by you.'),
    Rank.coastKeeper => tr('The whole shore is lit because of you.'),
  };
}

extension ReturnedText on Returned {
  String get label => switch (this) {
    Returned.grass => tr('Dune grass'),
    Returned.crab => tr('The crab'),
    Returned.gulls => tr('The gulls'),
    Returned.thrift => tr('Sea thrift'),
    Returned.dinghy => tr('The red dinghy'),
    Returned.starfish => tr('The starfish'),
    Returned.poppies => tr('Horned poppies'),
    Returned.heron => tr('The heron'),
    Returned.seal => tr('The seal'),
    Returned.sailboat => tr('The sailing boat'),
    Returned.pine => tr('The wind pine'),
    Returned.turtle => tr('The turtle'),
    Returned.dolphins => tr('The dolphins'),
    Returned.trawler => tr('The trawler'),
    Returned.whale => tr('The whale'),
    Returned.tallShip => tr('The tall ship'),
  };

  String get needText => switch (need) {
    Need.days => trn(
      amount,
      'Comes back after {n} smoke-free day',
      'Comes back after {n} smoke-free days',
    ),
    Need.lanterns => trn(
      amount,
      'Comes back with {n} lantern',
      'Comes back with {n} lanterns',
    ),
    Need.lessons => trn(
      amount,
      'Comes back after {n} lesson',
      'Comes back after {n} lessons',
    ),
    Need.checkIns => trn(
      amount,
      'Comes back after {n} check-in',
      'Comes back after {n} check-ins',
    ),
  };
}

extension QuestText on Quest {
  String get label => switch (this) {
    Quest.checkIn => tr('Say how you are'),
    Quest.lesson => tr('Read today’s lesson'),
    Quest.practice => tr('Practise SOS while it is calm'),
    Quest.reason => tr('Add a reason'),
    Quest.planForTrigger => tr('Write a plan for your toughest moment'),
    Quest.voiceNote => tr('Record a note to yourself'),
    Quest.contact => tr('Choose someone to call'),
    Quest.moneyGoal => tr('Name something to save for'),
    Quest.water => tr('Drink a large glass of water'),
    Quest.walk => tr('Walk for five minutes'),
    Quest.otherRoute => tr('Take one habit another way today'),
    Quest.tellSomeone => tr('Tell someone how it is going'),
    Quest.keepHandsBusy => tr('Carry something for your hands'),
    Quest.fiveQuietMinutes => tr('Five minutes without a screen'),
    Quest.thankYourself => tr('Name one thing you did well'),
    Quest.planTheEvening => tr('Decide how tonight will go'),
  };

  /// Where to do it, if it is done in the app.
  String? get route => switch (this) {
    Quest.checkIn => '/checkin',
    Quest.lesson => '/lessons',
    Quest.practice => '/sos?practice=1',
    Quest.reason => '/plan/reasons',
    Quest.planForTrigger => '/plan/edit',
    Quest.voiceNote => '/plan/voice',
    Quest.contact => '/plan',
    Quest.moneyGoal => '/money',
    _ => null,
  };
}

extension ShopText on ShopItem {
  String get label => switch (this) {
    ShopItem.coastHome => tr('Home coast'),
    ShopItem.coastNorth => tr('Northern lights'),
    ShopItem.coastSouth => tr('Warm south'),
    ShopItem.coastWinter => tr('Winter'),
    ShopItem.houseClassic => tr('Classic'),
    ShopItem.houseStriped => tr('Red stripes'),
    ShopItem.houseStone => tr('Old stone'),
    ShopItem.houseIron => tr('Iron frame'),
    ShopItem.outfitNone => tr('Just feathers'),
    ShopItem.outfitScarf => tr('Red scarf'),
    ShopItem.outfitRainHat => tr('Rain hat'),
    ShopItem.outfitCap => tr('Captain’s cap'),
    ShopItem.outfitFlower => tr('Thrift flower'),
    ShopItem.frameNone => tr('Plain'),
    ShopItem.frameRope => tr('Rope'),
    ShopItem.frameShell => tr('Shells'),
    ShopItem.frameKelp => tr('Kelp'),
  };
}

extension SlotText on ShopSlot {
  String get label => switch (this) {
    ShopSlot.coast => tr('Coast'),
    ShopSlot.lighthouse => tr('Lighthouse'),
    ShopSlot.outfit => tr('For Gale'),
    ShopSlot.frame => tr('Badge frame'),
  };
}

// ------------------------------------------------------------- formats

DateFormat get _time =>
    L10n.hours24 ? DateFormat.Hm(L10n.code) : DateFormat.jm(L10n.code);

String hourText(int hour) => _time.format(DateTime(2026, 1, 1, hour % 24));

String windowText(int hour) =>
    tr('{from} to {to}', {'from': hourText(hour), 'to': hourText(hour + 2)});

/// Why the forecast says so, in one sentence that can be counted.
String whyText(RiskWindow w) => w.strongOnly
    ? tr('{hits} of your last {of} strong cravings came between {window}.', {
        'hits': w.hits,
        'of': w.of,
        'window': tr('{from} and {to}', {
          'from': hourText(w.hour),
          'to': hourText(w.hour + 2),
        }),
      })
    : tr('{hits} of your last {of} cravings came between {window}.', {
        'hits': w.hits,
        'of': w.of,
        'window': tr('{from} and {to}', {
          'from': hourText(w.hour),
          'to': hourText(w.hour + 2),
        }),
      });

String money(double v, String currency, {bool cents = false}) =>
    NumberFormat.simpleCurrency(
      locale: L10n.code,
      name: currency,
      decimalDigits: cents ? null : 0,
    ).format(v);

/// "99.6%". The value is already rounded down, so 100 stays honest.
String percent(double v) => (NumberFormat.percentPattern(
  L10n.code,
)..maximumFractionDigits = 1).format(v / 100);

String number(num v) => NumberFormat.decimalPattern(L10n.code).format(v);

String dateText(int ms) =>
    DateFormat.MMMd(L10n.code).format(DateTime.fromMillisecondsSinceEpoch(ms));

String longDate(int ms) =>
    DateFormat.MMMMEEEEd(L10n.code)
        .format(DateTime.fromMillisecondsSinceEpoch(ms));

String timeText(int ms) =>
    _time.format(DateTime.fromMillisecondsSinceEpoch(ms));

/// "Today, 13:05", "Yesterday, 9:12" or "3 Mar, 20:40".
String momentText(int ms, int now) {
  final day = startOfLocalDay(ms), today = startOfLocalDay(now);
  final time = timeText(ms);
  if (day == today) return tr('Today, {time}', {'time': time});
  if (nextLocalDay(day) == today) {
    return tr('Yesterday, {time}', {'time': time});
  }
  return tr('{date}, {time}', {'date': dateText(ms), 'time': time});
}

/// A length of time in its two largest units: "3 days 4 hours".
String spanText(int ms) {
  final p = splitDuration(ms);
  String d(int n) => trn(n, '{n} day', '{n} days');
  String h(int n) => trn(n, '{n} hour', '{n} hours');
  String m(int n) => trn(n, '{n} minute', '{n} minutes');
  if (p.days >= 365) {
    final y = p.days ~/ 365;
    return trn(y, '{n} year', '{n} years');
  }
  if (p.days > 6) return d(p.days);
  if (p.days > 0) {
    return p.hours == 0 ? d(p.days) : '${d(p.days)} ${h(p.hours)}';
  }
  if (p.hours > 0) {
    return p.minutes == 0 ? h(p.hours) : '${h(p.hours)} ${m(p.minutes)}';
  }
  return m(p.minutes);
}
