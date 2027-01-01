// Pure data types shared by every layer. No Flutter, no SQLite imports here.

class DangerWindow {
  const DangerWindow({
    required this.id,
    required this.label,
    required this.hour,
    required this.minute,
    required this.enabled,
  });

  final String id;
  final String label;
  final int hour; // 0-23, local time
  final int minute; // 0-59
  final bool enabled;

  DangerWindow copyWith({int? hour, int? minute, bool? enabled}) =>
      DangerWindow(
        id: id,
        label: label,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        enabled: enabled ?? this.enabled,
      );

  Map<String, Object> toJson() => {
    'id': id,
    'label': label,
    'hour': hour,
    'minute': minute,
    'enabled': enabled,
  };

  static DangerWindow fromJson(Map<String, dynamic> json) => DangerWindow(
    id: json['id'] as String,
    label: json['label'] as String,
    hour: (json['hour'] as num).toInt(),
    minute: (json['minute'] as num).toInt(),
    enabled: json['enabled'] as bool,
  );

  @override
  bool operator ==(Object other) =>
      other is DangerWindow &&
      other.id == id &&
      other.label == label &&
      other.hour == hour &&
      other.minute == minute &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(id, label, hour, minute, enabled);
}

class Settings {
  const Settings({
    required this.cigsPerDay,
    required this.packPrice,
    required this.cigsPerPack,
    required this.currency,
    required this.quitAt,
    required this.dangerWindows,
    required this.voiceNotePath,
    required this.onboarded,
    required this.remindersEnabled,
  });

  final double cigsPerDay;
  final double packPrice;
  final int cigsPerPack;
  final String currency; // ISO 4217 code, e.g. "EUR", "TND"
  final int quitAt; // epoch ms
  final List<DangerWindow> dangerWindows;
  final String? voiceNotePath; // relative to the documents folder
  final bool onboarded;
  final bool remindersEnabled;

  static const _unset = Object();

  Settings copyWith({
    double? cigsPerDay,
    double? packPrice,
    int? cigsPerPack,
    String? currency,
    int? quitAt,
    List<DangerWindow>? dangerWindows,
    Object? voiceNotePath = _unset,
    bool? onboarded,
    bool? remindersEnabled,
  }) => Settings(
    cigsPerDay: cigsPerDay ?? this.cigsPerDay,
    packPrice: packPrice ?? this.packPrice,
    cigsPerPack: cigsPerPack ?? this.cigsPerPack,
    currency: currency ?? this.currency,
    quitAt: quitAt ?? this.quitAt,
    dangerWindows: dangerWindows ?? this.dangerWindows,
    voiceNotePath: identical(voiceNotePath, _unset)
        ? this.voiceNotePath
        : voiceNotePath as String?,
    onboarded: onboarded ?? this.onboarded,
    remindersEnabled: remindersEnabled ?? this.remindersEnabled,
  );
}

/// Enum values carry the exact strings stored in SQLite.
enum Trigger {
  stress('stress'),
  coffee('coffee'),
  afterMeal('after_meal'),
  alcohol('alcohol'),
  social('social'),
  boredom('boredom'),
  workBreak('work_break'),
  other('other');

  const Trigger(this.id);
  final String id;

  static Trigger? fromId(String? id) =>
      values.where((t) => t.id == id).firstOrNull;
}

enum Countermeasure {
  sosSession('sos_session'),
  gumOrSnack('gum_or_snack'),
  water('water'),
  walk('walk'),
  leaveSituation('leave_situation'),
  callSomeone('call_someone'),
  nothingPlanned('nothing_planned'),
  other('other');

  const Countermeasure(this.id);
  final String id;

  static Countermeasure? fromId(String? id) =>
      values.where((c) => c.id == id).firstOrNull;
}

/// How strong a craving was at the end of an SOS session.
enum Outcome {
  passed,
  weaker,
  strong,
  smoked;

  static Outcome? fromId(String? id) =>
      values.where((o) => o.name == id).firstOrNull;
}

enum Place {
  home,
  work,
  outside,
  car,
  bar,
  friends;

  static Place? fromId(String? id) =>
      values.where((o) => o.name == id).firstOrNull;
}

/// The ways through a craving, in the order of the tabs: something for the
/// hands, something for the head, and people, mixed. Saved by name.
enum SosTool {
  breathe,
  bubbles,
  notice,
  sand,

  /// The signal flags.
  focus,
  call,
  glass,
  move,
  stars,
  stones,
  reasons,
  turn,
  pairs,
  lanterns,
  voice;

  static SosTool? fromId(String? id) =>
      values.where((o) => o.name == id).firstOrNull;
}

enum EventType { resisted, slip }

enum EventSource { sos, manual }

class CravingEvent {
  const CravingEvent({
    this.id,
    required this.type,
    required this.at,
    required this.cigarettes,
    this.trigger,
    this.missing,
    required this.source,
    this.note,
    this.intensity,
    this.outcome,
    this.place,
  });

  /// Null for an event the database has not stored yet.
  final int? id;
  final EventType type;
  final int at; // epoch ms
  final int cigarettes; // 0 for resisted urges
  final Trigger? trigger;
  final Countermeasure? missing;
  final EventSource source;
  final String? note;
  final int? intensity; // 1..5, how strong it was
  final Outcome? outcome;
  final Place? place;

  bool get isSlip => type == EventType.slip;

  CravingEvent copyWith({
    int? id,
    Trigger? trigger,
    Countermeasure? missing,
    int? intensity,
    Place? place,
    String? note,
  }) => CravingEvent(
    id: id ?? this.id,
    type: type,
    at: at,
    cigarettes: cigarettes,
    trigger: trigger ?? this.trigger,
    missing: missing ?? this.missing,
    source: source,
    note: note ?? this.note,
    intensity: intensity ?? this.intensity,
    outcome: outcome,
    place: place ?? this.place,
  );
}

class MilestoneSelfie {
  const MilestoneSelfie({
    required this.milestoneId,
    required this.path,
    required this.takenAt,
  });

  final String milestoneId;
  final String path; // relative to the documents folder
  final int takenAt;
}

class WishItem {
  const WishItem({
    required this.id,
    required this.title,
    required this.price,
    required this.createdAt,
    this.reachedAt,
  });

  final int id;
  final String title;
  final double price;
  final int createdAt;

  /// When the savings first covered it. Never taken back.
  final int? reachedAt;
}

/// One attempt at stopping. Choosing a new quit date ends one and starts
/// another; none is ever deleted.
class QuitSpan {
  const QuitSpan({this.id, required this.start, this.end});
  final int? id;
  final int start;
  final int? end;
}

/// "If this happens, I will…"
class IfThenPlan {
  const IfThenPlan({
    this.id,
    required this.trigger,
    required this.ifText,
    required this.thenText,
    required this.updatedAt,
  });
  final int? id;
  final Trigger trigger;
  final String ifText;
  final String thenText;
  final int updatedAt;
}

enum ReasonKind { text, photo, audio }

class Reason {
  const Reason({
    this.id,
    required this.kind,
    this.body = '',
    this.path,
    required this.createdAt,
  });
  final int? id;
  final ReasonKind kind;
  final String body;
  final String? path; // relative to the documents folder
  final int createdAt;
}

class CheckIn {
  const CheckIn({
    this.id,
    required this.at,
    required this.mood,
    required this.urge,
    this.note,
  });
  final int? id;
  final int at;
  final int mood; // 1 very low .. 5 very good
  final int urge; // 0 none .. 4 very strong
  final String? note;
}

/// One tool used in one SOS session, with how that round ended.
class ToolUse {
  const ToolUse({
    required this.tool,
    required this.at,
    required this.seconds,
    required this.outcome,
  });
  final SosTool tool;
  final int at;
  final int seconds;
  final Outcome outcome;
}

const defaultDangerWindows = <DangerWindow>[
  DangerWindow(
    id: 'morning_coffee',
    label: 'Morning coffee',
    hour: 7,
    minute: 30,
    enabled: true,
  ),
  DangerWindow(
    id: 'work_break',
    label: 'Work break',
    hour: 10,
    minute: 30,
    enabled: false,
  ),
  DangerWindow(
    id: 'after_lunch',
    label: 'After lunch',
    hour: 13,
    minute: 0,
    enabled: true,
  ),
  DangerWindow(
    id: 'after_dinner',
    label: 'After dinner',
    hour: 19,
    minute: 30,
    enabled: true,
  ),
  DangerWindow(
    id: 'evening_drink',
    label: 'Evening drink',
    hour: 21,
    minute: 30,
    enabled: false,
  ),
];

const defaultSettings = Settings(
  cigsPerDay: 15,
  packPrice: 0,
  cigsPerPack: 20,
  currency: 'EUR',
  quitAt: 0,
  dangerWindows: defaultDangerWindows,
  voiceNotePath: null,
  onboarded: false,
  remindersEnabled: false,
);
