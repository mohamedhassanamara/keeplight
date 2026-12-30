import 'package:flutter/widgets.dart' show IconData;

import '../../content/content.dart';
import '../../content/labels.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../domain/game.dart';
import '../../domain/standing.dart';
import '../../store/app_store.dart';

/// The one thing worth doing now.
class NextAction {
  const NextAction(this.icon, this.title, this.sub, this.route);
  final IconData icon;
  final String title;
  final String sub;
  final String? route;
}

/// The lesson to offer: the first unread one that belongs to this phase.
Lesson? nextLesson(AppStore s) {
  final after = s.phase == Phase.after;
  return Content.lessons
          .where((l) => l.after == after && !s.lessonsRead.contains(l.id))
          .firstOrNull ??
      (after
          ? Content.lessons
                .where((l) => !s.lessonsRead.contains(l.id))
                .firstOrNull
          : null);
}

NextAction nextAction(AppStore s) {
  final hour = DateTime.now().hour;
  if (s.standing.smokingAgain) {
    return NextAction(
      Ic.calendar,
      tr('Pick a new start date'),
      tr('Everything you built stays'),
      '/newdate',
    );
  }
  final slip = s.openSlip;
  if (slip != null) {
    return NextAction(
      Ic.plan,
      tr('One minute to look at it'),
      tr('What was missing, and one small change'),
      '/slip?id=${slip.id}',
    );
  }

  if (s.phase == Phase.before) {
    return _prepare(s);
  }

  final risk = s.riskSoon();
  if (risk != null) {
    final plan = s.planFor(risk.trigger);
    return NextAction(
      Ic.clock,
      tr('Be ready for {window}', {'window': windowText(risk.hour)}),
      plan != null
          ? '${plan.ifText}, ${tr('I will')} ${plan.thenText}'
          : whyText(risk),
      plan != null ? '/plan' : '/plan/edit?trigger=${risk.trigger?.id ?? ''}',
    );
  }
  if (!s.checkedInToday && (s.phase == Phase.first72 || hour >= 17)) {
    return NextAction(
      Ic.smiley,
      tr('How are you now?'),
      tr('Two taps'),
      '/checkin',
    );
  }
  final lesson = nextLesson(s);
  if (lesson != null && !s.lessonReadToday && s.phase != Phase.after) {
    return NextAction(
      Ic.book,
      lesson.title,
      tr('Today’s lesson, one minute'),
      '/lesson/${lesson.id}',
    );
  }
  final read = s.lessonsRead.lastOrNull;
  final open = read == null || s.actionsDone.contains(read)
      ? null
      : Content.lesson(read);
  if (open != null && s.lessonReadToday) {
    return NextAction(
      Ic.target,
      open.action,
      tr('Today’s small action'),
      '/lesson/${open.id}',
    );
  }
  final top = s.topTrigger;
  if (top != null && s.planFor(top) == null) {
    return NextAction(
      Ic.plan,
      tr('A plan for {trigger}', {'trigger': top.label.toLowerCase()}),
      tr('Your toughest moment lately'),
      '/plan/edit?trigger=${top.id}',
    );
  }
  if (!s.checkedInToday) {
    return NextAction(
      Ic.smiley,
      tr('How are you now?'),
      tr('Two taps'),
      '/checkin',
    );
  }
  final quest = s.quests.where((q) => !s.questDone(q)).firstOrNull;
  if (quest != null) {
    return NextAction(
      Ic.target,
      quest.label,
      tr('One of today’s small things'),
      quest.route ?? '/keeper',
    );
  }
  return NextAction(
    Ic.check,
    tr('Nothing to do now'),
    tr('All done for today. Enjoy the view.'),
    null,
  );
}

NextAction _prepare(AppStore s) {
  if (s.reasons.isEmpty) {
    return NextAction(
      Ic.reasons,
      tr('Write your first reason'),
      tr('You will read it on a hard day'),
      '/plan/reasons',
    );
  }
  if (s.plans.isEmpty) {
    return NextAction(
      Ic.plan,
      tr('Plan your hardest moment'),
      tr('If this happens, I will…'),
      '/plan/edit',
    );
  }
  if (s.settings.voiceNotePath == null) {
    return NextAction(
      Ic.voice,
      tr('Record a note to yourself'),
      tr('For the moment you need it most'),
      '/plan/voice',
    );
  }
  if (s.contact == null) {
    return NextAction(
      Ic.call,
      tr('Choose someone to call'),
      tr('One person is enough'),
      '/plan',
    );
  }
  if (!s.ledger.any((e) => e.source == XpSource.practice.name)) {
    return NextAction(
      Ic.lighthouse,
      tr('Try SOS while it is calm'),
      tr('So your hands know the way'),
      '/sos?practice=1',
    );
  }
  final lesson = nextLesson(s);
  if (lesson != null && !s.lessonReadToday) {
    return NextAction(
      Ic.book,
      lesson.title,
      tr('A head start, one minute'),
      '/lesson/${lesson.id}',
    );
  }
  return NextAction(
    Ic.check,
    tr('You are ready'),
    tr('Everything is prepared. The light is on.'),
    '/plan',
  );
}
