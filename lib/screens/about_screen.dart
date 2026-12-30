import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/milestones.dart';
import '../widgets/common.dart';

const _sources = <MilestoneSource>[
  whoBenefits,
  nhsTimeline,
  MilestoneSource(
    'NHS Better Health: Understand your smoking triggers and cravings',
    'https://www.nhs.uk/better-health/quit-smoking/staying-smoke-free/understand-your-smoking-triggers-and-cravings/',
  ),
  MilestoneSource(
    'Balban et al. (2023), Brief structured respiration practices enhance mood and reduce physiological arousal, Cell Reports Medicine',
    'https://pmc.ncbi.nlm.nih.gov/articles/PMC9873947',
  ),
];

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget p(String text) => Text(text, style: bodyText);
    return Scaffold(
      body: Screen(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextLink('‹ Back', onTap: () => context.pop()),
          ),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snap) => ScreenTitle(
              title: 'About Intercept',
              subtitle: 'Version ${snap.data?.version ?? '…'}',
            ),
          ),
          Section(
            title: 'Health disclaimer',
            children: [
              p(
                'Intercept is a self-help support tool. It is not medical treatment, it does not diagnose anything, and it does not replace advice from a doctor, pharmacist or stop-smoking service.',
              ),
              p(
                'Health milestones are general information from public health bodies about people who stop smoking. They are averages, not predictions about your body.',
              ),
              p(
                'If you feel unwell, have chest pain or trouble breathing, or feel unsafe, contact a health professional or your local emergency number.',
              ),
            ],
          ),
          Section(
            title: 'Getting more support',
            children: [
              p(
                'Quitting is easier with help. A pharmacist, your doctor or a local stop-smoking service can talk you through support options, including medicines that reduce cravings.',
              ),
            ],
          ),
          Section(
            title: 'How the numbers work',
            children: [
              p('Smoke-free time counts from your quit time and never resets.'),
              p(
                'Cigarettes avoided = your usual cigarettes per day × days since your quit time, minus cigarettes logged in slips. Money saved = cigarettes avoided × (pack price ÷ cigarettes per pack).',
              ),
              p(
                "Smoke-free % = 1 − cigarettes smoked ÷ cigarettes you would have smoked (at least one day's worth), rounded down. Cravings resisted = resisted urges ÷ (resisted urges + slips).",
              ),
              p(
                'The 3-minute SOS session is a design choice: public health guidance says cravings usually pass within a few minutes. The breathing exercise is based on cyclic sighing, studied for stress, not specifically for smoking.',
              ),
            ],
          ),
          Section(
            title: 'Sources',
            children: [
              for (final s in _sources)
                TextLink(
                  '${s.name} ↗',
                  underline: true,
                  onTap: () => launchUrl(
                    Uri.parse(s.url),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
            ],
          ),
          Section(
            title: 'Privacy',
            children: [
              p(
                'Everything stays on this phone: settings, logs, your voice note and selfies. Intercept has no account, no server, no analytics and no ads, and it makes no network requests of its own.',
              ),
              p(
                'Uninstalling the app deletes all of its data, including your voice note and selfies. Settings → Delete all data removes it without uninstalling.',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
