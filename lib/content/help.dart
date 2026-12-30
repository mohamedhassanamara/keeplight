import '../core/l10n.dart';

/// Who to call, by the phone's region. Each number comes from an official
/// page that was opened; see docs/next/HEALTH_SOURCES.md.
class HelpLine {
  const HelpLine(this.name, this.number);
  final String name;
  final String number;
}

const _eu = {
  'AT', 'BE', 'BG', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI', 'FR', 'GR', //
  'HR', 'HU', 'IE', 'IT', 'LT', 'LU', 'LV', 'MT', 'NL', 'PL', 'PT', 'RO', //
  'SE', 'SI', 'SK',
};

/// Empty for a region without verified numbers: the page then says to use the
/// local number and links to a directory by country.
List<HelpLine> helpFor(String? region) => switch (region) {
  'FR' => [
    HelpLine(tr('Emergency'), '112'),
    HelpLine(tr('Someone to talk to, day and night'), '3114'),
    HelpLine(tr('Medical emergency (SAMU)'), '15'),
  ],
  'GB' => [
    HelpLine(tr('Emergency'), '999'),
    HelpLine(tr('Samaritans, day and night'), '116123'),
    HelpLine(tr('NHS, choose mental health'), '111'),
  ],
  'US' || 'CA' => [
    HelpLine(tr('Emergency'), '911'),
    HelpLine(tr('Crisis line, day and night'), '988'),
  ],
  'AU' => [
    HelpLine(tr('Emergency'), '000'),
    HelpLine(tr('Lifeline, day and night'), '131114'),
  ],
  'TN' => [HelpLine(tr('Ambulance'), '190'), HelpLine(tr('Police'), '197')],
  _ when _eu.contains(region) => [HelpLine(tr('Emergency'), '112')],
  _ => const [],
};

const helpDirectory = 'https://findahelpline.com/';
