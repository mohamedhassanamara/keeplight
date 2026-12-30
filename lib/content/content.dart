import '../core/l10n.dart';
import '../domain/milestones.dart';

/// A page the app's health claims come from. All were opened and read; see
/// docs/next/HEALTH_SOURCES.md.
class Source {
  const Source(this.name, this.url);
  final String name;
  final String url;
}

const _nhs = 'https://www.nhs.uk/better-health/quit-smoking';

const sources = <String, Source>{
  'WHO-1': Source(
    'World Health Organization',
    'https://www.who.int/news-room/questions-and-answers/item/tobacco-health-benefits-of-smoking-cessation',
  ),
  'NHS-1': Source(
    'NHS',
    '$_nhs/ready-to-quit-smoking/what-could-happen-when-you-quit-smoking/',
  ),
  'NHS-2': Source(
    'NHS',
    '$_nhs/staying-smoke-free/understand-your-smoking-triggers-and-cravings/',
  ),
  'NHS-3': Source(
    'NHS',
    '$_nhs/staying-smoke-free/managing-nicotine-withdrawal-symptoms/',
  ),
  'NHS-4': Source(
    'NHS',
    '$_nhs/why-quit-smoking/benefits-of-quitting-smoking/',
  ),
  'NHS-5': Source(
    'NHS',
    'https://www.nhs.uk/live-well/quit-smoking/stopping-smoking-mental-health-benefits/',
  ),
  'NHS-6': Source(
    'NHS',
    '$_nhs/ready-to-quit-smoking/find-the-best-stop-smoking-products-for-you/',
  ),
  'NHS-7': Source(
    'NHS',
    '$_nhs/ready-to-quit-smoking/explore-your-support-options/',
  ),
};

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.body,
    required this.takeaway,
    required this.action,
    this.source,
    this.after = false,
  });
  final String id, title, body, takeaway, action;
  final String? source;

  /// For the time after the first four weeks.
  final bool after;
}

class MilestoneText {
  const MilestoneText({
    required this.when,
    required this.title,
    required this.body,
    required this.place,
    required this.source,
  });
  final String when, title, body, place, source;
}

class GaleLine {
  const GaleLine(this.id, this.when, this.text);
  final String id, when, text;
}

/// The long texts, from `assets/content/<language>/`.
abstract final class Content {
  static List<Lesson> lessons = const [];
  static Map<Milestone, MilestoneText> milestones = const {};
  static List<GaleLine> gale = const [];
  static Map<String, String> voice = const {};

  static Future<void> load() async {
    final all = await Future.wait([
      for (final n in ['lessons', 'milestones', 'gale', 'voice'])
        L10n.content(n),
    ]);
    lessons = [
      for (final j in (all[0] as List).cast<Map<String, dynamic>>())
        Lesson(
          id: j['id'] as String,
          title: j['title'] as String,
          body: j['body'] as String,
          takeaway: j['takeaway'] as String,
          action: j['action'] as String,
          source: j['source'] as String?,
          after: j['after'] == true,
        ),
    ];
    final m = all[1] as Map<String, dynamic>;
    milestones = {
      for (final k in Milestone.values)
        k: () {
          final j = m[k.name] as Map<String, dynamic>;
          return MilestoneText(
            when: j['when'] as String,
            title: j['title'] as String,
            body: j['body'] as String,
            place: j['place'] as String,
            source: j['source'] as String,
          );
        }(),
    };
    gale = [
      for (final j in (all[2] as List).cast<Map<String, dynamic>>())
        GaleLine(j['id'] as String, j['when'] as String, j['text'] as String),
    ];
    voice = (all[3] as Map<String, dynamic>).cast<String, String>();
  }

  /// What the guide says; also shown on screen.
  static String line(String clip) => voice[clip] ?? '';

  static Lesson? lesson(String id) =>
      lessons.where((l) => l.id == id).firstOrNull;
}
