import 'time.dart';

class MilestoneSource {
  const MilestoneSource(this.name, this.url);
  final String name;
  final String url;
}

const whoBenefits = MilestoneSource(
  'WHO: Health benefits of smoking cessation',
  'https://www.who.int/news-room/q-a-detail/health-benefits-of-smoking-cessation',
);

const nhsTimeline = MilestoneSource(
  'NHS Better Health: What could happen when you quit smoking',
  'https://www.nhs.uk/better-health/quit-smoking/ready-to-quit-smoking/what-could-happen-when-you-quit-smoking/',
);

class Milestone {
  const Milestone({
    required this.id,
    required this.offsetMs,
    required this.label,
    required this.title,
    required this.summary,
    required this.detail,
    required this.sources,
  });

  final String id;
  final int offsetMs; // time after the quit time
  final String label;
  final String title;
  final String summary;
  final String detail;
  final List<MilestoneSource> sources;
}

const _list = <Milestone>[
  Milestone(
    id: 'm20',
    offsetMs: 20 * minuteMs,
    label: '20 minutes',
    title: 'Heart rate settling',
    summary: 'Heart rate and blood pressure begin to drop.',
    detail: 'WHO lists a drop in heart rate and blood pressure within 20 minutes of quitting. The NHS suggests checking your pulse: it is already starting to return to normal.',
    sources: [whoBenefits, nhsTimeline],
  ),
  Milestone(
    id: 'h8',
    offsetMs: 8 * hourMs,
    label: '8 hours',
    title: 'Oxygen recovering',
    summary: 'Carbon monoxide in your blood has roughly halved.',
    detail: 'The NHS says that after 8 hours your oxygen levels are recovering and carbon monoxide in your blood has reduced by about half. WHO gives 12 hours for carbon monoxide to return to normal.',
    sources: [nhsTimeline, whoBenefits],
  ),
  Milestone(
    id: 'h48',
    offsetMs: 48 * hourMs,
    label: '48 hours',
    title: 'Carbon monoxide cleared',
    summary: 'Carbon monoxide at non-smoker levels. Taste and smell improving.',
    detail: 'According to the NHS, by 48 hours carbon monoxide has dropped to the level of a non-smoker, your lungs are clearing out mucus, and taste and smell are improving. More coughing at this stage can be part of that clearing.',
    sources: [nhsTimeline],
  ),
  Milestone(
    id: 'h72',
    offsetMs: 72 * hourMs,
    label: '72 hours',
    title: 'Breathing easier',
    summary: 'Breathing may feel easier as your airways relax.',
    detail: 'The NHS explains that if breathing feels easier around now, it is because the bronchial tubes have started to relax, and energy is likely increasing.',
    sources: [nhsTimeline],
  ),
  Milestone(
    id: 'w2',
    offsetMs: 2 * weekMs,
    label: '2 weeks',
    title: 'Circulation improving',
    summary: 'Circulation and lung function start to improve.',
    detail: 'WHO describes improved circulation and lung function between 2 and 12 weeks after quitting. This milestone marks the start of that window.',
    sources: [whoBenefits, nhsTimeline],
  ),
  Milestone(
    id: 'mo1',
    offsetMs: 1 * monthMs,
    label: '1 month',
    title: 'Fewer coughs ahead',
    summary: 'Coughing and shortness of breath begin to decrease.',
    detail: 'WHO places decreasing coughing and shortness of breath between 1 and 9 months. The NHS gives 3 to 9 months, with lung function increasing by up to 10%. Both describe a gradual change, not a single day.',
    sources: [whoBenefits, nhsTimeline],
  ),
  Milestone(
    id: 'w12',
    offsetMs: 12 * weekMs,
    label: '12 weeks',
    title: 'Circulation window complete',
    summary: 'The 2–12 week window of circulation and lung improvements is complete.',
    detail: 'You have now passed the full window in which WHO describes circulation and lung function improving.',
    sources: [whoBenefits],
  ),
  Milestone(
    id: 'mo9',
    offsetMs: 9 * monthMs,
    label: '9 months',
    title: 'Lungs working better',
    summary: 'The window of reduced coughing and breathlessness is complete.',
    detail: 'Both WHO (1–9 months) and the NHS (3–9 months) place improvements in coughing, wheezing and breathlessness by this point, as lung function improves.',
    sources: [whoBenefits, nhsTimeline],
  ),
  Milestone(
    id: 'y1',
    offsetMs: 1 * yearMs,
    label: '1 year',
    title: 'Heart risk about halved',
    summary: 'Risk of coronary heart disease is about half that of a smoker.',
    detail: "WHO states that after 1 year the risk of coronary heart disease is about half that of a smoker's. The NHS describes the risk of heart attack as halved compared with a smoker's.",
    sources: [whoBenefits, nhsTimeline],
  ),
  Milestone(
    id: 'y5',
    offsetMs: 5 * yearMs,
    label: '5 years',
    title: 'Stroke risk falling',
    summary: "Stroke risk keeps falling toward a non-smoker's.",
    detail: "WHO states that stroke risk is reduced to that of a non-smoker 5 to 15 years after quitting.",
    sources: [whoBenefits],
  ),
];

/// Sorted by time: "1 month" (30 days) comes before "12 weeks" (84 days).
final List<Milestone> milestones = List.unmodifiable(
  [..._list]..sort((a, b) => a.offsetMs.compareTo(b.offsetMs)),
);

const milestoneNote =
    'Population averages from public health bodies, not predictions for you. Milestones count time since your quit date; slips are tracked separately and never reset them.';

class MilestoneProgress {
  const MilestoneProgress({
    required this.next,
    required this.previousOffsetMs,
    required this.fraction,
    required this.remainingMs,
  });

  final Milestone next;
  final int previousOffsetMs;
  final double fraction; // 0..1 between previous and next milestone
  final int remainingMs;
}

MilestoneProgress? nextMilestone(int elapsedMs) {
  var previous = 0;
  for (final m in milestones) {
    if (elapsedMs < m.offsetMs) {
      final span = m.offsetMs - previous;
      return MilestoneProgress(
        next: m,
        previousOffsetMs: previous,
        fraction: span > 0 ? (elapsedMs - previous) / span : 0,
        remainingMs: m.offsetMs - elapsedMs,
      );
    }
    previous = m.offsetMs;
  }
  return null;
}

bool isUnlocked(Milestone milestone, int elapsedMs) =>
    elapsedMs >= milestone.offsetMs;

Milestone? findMilestone(String id) =>
    milestones.where((m) => m.id == id).firstOrNull;
