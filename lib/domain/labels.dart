import 'types.dart';

/// Exhaustive switches: adding an enum value without a label is a compile error.
String triggerLabel(Trigger t) => switch (t) {
  Trigger.stress => 'Stress',
  Trigger.coffee => 'Coffee',
  Trigger.afterMeal => 'After a meal',
  Trigger.alcohol => 'Alcohol',
  Trigger.social => 'Social situation',
  Trigger.boredom => 'Boredom',
  Trigger.workBreak => 'Work break',
  Trigger.other => 'Something else',
};

String countermeasureLabel(Countermeasure c) => switch (c) {
  Countermeasure.sosSession => 'An SOS session',
  Countermeasure.gumOrSnack => 'Gum or a snack',
  Countermeasure.water => 'Water',
  Countermeasure.walk => 'A short walk',
  Countermeasure.leaveSituation => 'Leaving the situation',
  Countermeasure.callSomeone => 'Someone to text or call',
  Countermeasure.nothingPlanned => 'I had nothing planned',
  Countermeasure.other => 'Something else',
};

String _plan(Countermeasure c) => switch (c) {
  Countermeasure.sosSession => 'Next time, open SOS the moment the urge starts. Most cravings pass within a few minutes.',
  Countermeasure.gumOrSnack => 'Keep sugar-free gum or a crunchy snack where you used to keep your cigarettes.',
  Countermeasure.water =>
    'Keep water with you and sip slowly while the urge peaks.',
  Countermeasure.walk =>
    'Pick a 5-minute walking route for this trigger before it happens again.',
  Countermeasure.leaveSituation =>
    'Decide now how you will step away from this situation next time.',
  Countermeasure.callSomeone => 'Choose one person you can text when this trigger hits, and tell them today.',
  Countermeasure.nothingPlanned =>
    'Pick one countermeasure for this trigger now, while it is fresh.',
  Countermeasure.other =>
    'Write down what would have helped and keep it where you will see it.',
};

String nextTimePlan(Countermeasure? missing) =>
    _plan(missing ?? Countermeasure.nothingPlanned);
