/// Short, practical, non-medical tips shown one per day on Today.
const dailyTips = <String>[
  'Cravings usually peak within a few minutes. Start SOS and let the wave pass.',
  'Delay, don\'t decide: tell yourself "not for the next 10 minutes".',
  'Sip a glass of cold water slowly when a craving hits.',
  'Change the routine around a danger window: coffee in a new spot, a walk after lunch.',
  'Tell someone you trust that you\'ve quit. Support makes slips less likely.',
  'Alcohol lowers your guard. Plan your SOS before a night out.',
  'A slip is information, not failure. Log it and look at the trigger.',
  'Watch the money grow: pick a wishlist item to work toward.',
  'Brushing your teeth after meals can take the edge off a craving.',
  'Tiredness makes cravings feel stronger. Protect your sleep this week.',
  'Keep your hands busy: a pen, a stress ball, or one round of the focus games.',
  'A pharmacist can explain nicotine replacement and other support options.',
  'Breathe out longer than you breathe in. It tells your body to slow down.',
  'Write down your top reason for quitting and keep it in your wallet.',
];

String tipForDay(DateTime day) {
  final dayOfYear = day.difference(DateTime(day.year)).inDays;
  return dailyTips[(dayOfYear + day.year) % dailyTips.length];
}

String greetingFor(DateTime now) => switch (now.hour) {
  < 5 => 'Late night',
  < 12 => 'Good morning',
  < 17 => 'Good afternoon',
  < 22 => 'Good evening',
  _ => 'Good night',
};
