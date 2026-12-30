# Intercept: ride the craving, keep the progress

An offline smoking-cessation app for Android and iOS, built with Flutter. This is a Flutter port of the
"Intercept — React Native Guided Project Walkthrough".

> **Health disclaimer:** Intercept is a self-help support tool. It is not medical treatment, does not diagnose
> anything, and does not replace a doctor, pharmacist, or stop-smoking service. Health milestones are general
> population information from public health bodies, not predictions for one person.

## Features

| Area | What the user sees |
| --- | --- |
| Onboarding | Cigarettes/day, pack price, quit time, danger windows, day-one voice note |
| Today | Greeting + day count, rolling smoke-free timer, count-up stats, glowing Harm-Reduction dial, next milestone, rippling SOS, tip of the day |
| SOS (180 s) | Breathing orb with step countdown + haptics (sigh or box); four focus games (Colors, Numbers, Bubbles, Echo); voice note + affirmation; hold-to-ride anchor with hold timer; confetti finish |
| Milestones | Timeline with locked/unlocked cards, countdowns, WHO/NHS sources, milestone selfies, savings wishlist |
| Log | "I resisted" (with Undo) and "I slipped" with a non-punitive 3-step debrief |
| Insights | 7/30/90-day trend, 24-hour "when cravings hit" chart, danger-window suggestion |
| Reminders | Local notification 10 minutes before each enabled danger window; tapping it opens SOS |

The timer never resets. Slips only adjust the success rate.

## Architecture

```text
lib/
  main.dart            boot (media paths, notifications, database), error/loading gate
  app.dart             go_router: onboarding redirect, bottom tabs (StatefulShellRoute), modal routes
  theme/               colors, spacing, radii, ThemeData
  domain/              pure Dart logic, no Flutter imports (unit-tested)
  db/                  sqflite connection + versioned migrations, repository (the only SQL)
  store/app_store.dart ChangeNotifier: the single source of state; keeps DB, files and reminders in sync
  services/            haptics, media files, local notifications
  widgets/             reusable UI (buttons, steppers, chips, dial, charts, recorder, settings fields)
  screens/             one file per screen
  features/sos/        the SOS session, breathing circle, focus games, voice phase
```

Screens only talk to the store; the store is the only caller of the repository; `domain/` holds every rule.

## Tech stack

| Concern | React Native guide | This Flutter port |
| --- | --- | --- |
| Navigation | Expo Router + `Stack.Protected` | `go_router` with `redirect` + `refreshListenable` |
| State | Zustand | `provider` + `ChangeNotifier` |
| Database | expo-sqlite | `sqflite` (same schema and migrations) |
| Animation / SVG | Reanimated, react-native-svg | implicit animations, `CustomPainter` |
| Audio | expo-audio | `record` + `just_audio` + `audio_session` |
| Camera | expo-camera | `camera` |
| Files | expo-file-system | `path_provider` + `dart:io` (relative paths stored) |
| Notifications | expo-notifications | `flutter_local_notifications` + `timezone` |
| Permissions | per-module APIs | `permission_handler` |
| Keep awake | expo-keep-awake | `wakelock_plus` |

One deliberate difference: React Native's responder system cannot reliably track a held anchor and a second
finger tapping the game, so the guide rests the anchor during the Stroop phase. Flutter delivers each pointer
independently, so here the hold-to-ride anchor stays active for the whole session.

## Run it

```bash
flutter pub get
flutter run
```

Camera, microphone, haptics and notifications need a physical phone to test properly.

## Tests

```bash
flutter test
```

Unit tests cover the progress math, milestones, analytics bucketing, Stroop rounds, wishlist allocation,
settings validation, quit-time and reminder arithmetic.

## Look and feel

- Shared motion kit in `lib/widgets/motion.dart`: staggered entrances, press feedback, count-ups, rolling digits, drifting ambient glow, confetti. Everything honours the system "reduce motion" setting.
- Translucent blurred tab bar, gradient cards (`cardDecoration` in `lib/theme/theme.dart`), Cupertino page transitions on iOS.

## App icon

The icon (a progress ring around a rising wave) is drawn in code by `BrandMarkPainter` (`lib/widgets/brand_mark.dart`), which the app also uses for its in-app brand mark. To regenerate every iOS, Android (legacy, round, adaptive) and website size:

```bash
flutter test tool/generate_icons_test.dart && ./tool/strip_ios_icon_alpha.sh
```

## Landing website

A static, tracker-free site lives in `website/` and deploys to GitHub Pages via `.github/workflows/deploy-website.yml` on pushes to `main` that touch `website/`. One-time setup: repo Settings → Pages → Source: GitHub Actions. Preview locally with `python3 -m http.server -d website 8000`. See `website/README.md`.

## Not ported yet

- Branded splash image (the launch background is already navy).
- Store builds and signing (the guide's EAS phase has no direct Flutter equivalent; use `flutter build appbundle` / `flutter build ipa`).

## Privacy

Everything stays on the phone: settings, logs, the voice note and selfies. No account, no server, no analytics.

## Sources

- [WHO: Health benefits of smoking cessation](https://www.who.int/news-room/q-a-detail/health-benefits-of-smoking-cessation)
- [NHS Better Health: What could happen when you quit smoking](https://www.nhs.uk/better-health/quit-smoking/ready-to-quit-smoking/what-could-happen-when-you-quit-smoking/)
- [NHS Better Health: Understand your smoking triggers and cravings](https://www.nhs.uk/better-health/quit-smoking/staying-smoke-free/understand-your-smoking-triggers-and-cravings/)
- [Balban et al. (2023), Cell Reports Medicine](https://pmc.ncbi.nlm.nih.gov/articles/PMC9873947)
