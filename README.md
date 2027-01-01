# Keeplight: keep the light on

An offline quit-smoking app for iPhone and Android, built with Flutter. A craving is a storm coming in from the sea. The user keeps the lighthouse on until it passes, and the coast slowly comes back to life.

> **Keeplight is self-help. It is not a medical treatment and has not been tested in a clinical study.** Support from a doctor, pharmacist or stop-smoking service, including nicotine replacement or medicine, can help more than an app alone; using them never counts as a slip. People who are pregnant, have a heart or mental health condition, or take medicine regularly should speak to a doctor first. Made for adults.

## What it does

| Area | What the user sees |
| --- | --- |
| SOS | One tap from every screen, a widget, Siri, the Action button or the Android quick tile. Breathing starts at once; fifteen activities, one swipe apart, without losing the time; one honest question at the end |
| Today | The coast, smoke-free days, one next action, SOS |
| Journey | Twelve places along the shore with their sources, private photos, a savings goal |
| Patterns | When cravings come, how strong they are, what helped, a forecast that says why, a weekly story |
| Plan | If-then plans, reasons, a note to yourself, one person to call, 34 short lessons |
| Slips | A debrief under a minute that changes the plan. Days, lanterns, places and ranks are never taken away |
| Keeper | Ranks, small daily quests, the weekly storm, what came back to the coast, a shop for looks only |
| Settings | Reminders (few and quiet), backup and restore, Face ID for photos, help when things are dark |

No account, no server, no analytics, no ads, no network calls. Links open the browser only when tapped.

## Code

```text
lib/
  main.dart, app.dart, shell.dart   start, routes, tabs
  core/       theme, motion, sound and haptics, drawing, localisation, shared widgets
  domain/     every rule, plain Dart, tested: days, money, forecast, reminders, XP
  db/         schema with migrations, and the only SQL
  store/      the one source of state
  services/   native bridge, media, notifications, backup
  content/    labels and the texts in assets/content/<language>/
  features/   one folder per part of the app; coast/ and companion/ are drawn in code
  debug/      demo profiles, debug builds only, with their own database
ios/KeeplightWidgets, ios/Shared    widgets, Control Center button, shortcut
android/…/Sos.kt                    quick tile and widget
tool/         scripts below
```

## Work on it

```bash
flutter run
flutter analyze
flutter test
```

| Script | Use |
| --- | --- |
| `tool/go.sh DEVICE` | Build for the simulator and install |
| `tool/screens.sh DEVICE OUT PROFILE name=/route …` | Photograph screens with a demo profile: `before day1 day3 day30 day90 day365` |
| `tool/film.sh`, `tool/look/frames.swift` | Film a moment and look at its frames |
| `dart run tool/l10n.dart` | Collect all texts into `assets/l10n/en.json` |
| `flutter test tool/look/icon_test.dart` | Draw the app icon in every size |
| `tool/make_sounds.py`, `tool/voice/record.py` | Make the sounds and the recorded guide |

To add a language, translate `assets/l10n/en.json` and the files in `assets/content/en/` into files with the new code. Layouts are checked for right to left.

The website in `website/` is static and deploys from `main`; see `website/README.md`.

## Sources and licences

Health statements come from pages of the NHS and the WHO, listed with date in [docs/next/HEALTH_SOURCES.md](docs/next/HEALTH_SOURCES.md). The font is Readex Pro (OFL), the icons are Phosphor (MIT). The guide's voice was generated with Kokoro-82M v1.0 (Apache 2.0); the model is not in the app. Art, sounds and texts are original.

Design, decisions and the report of the last large change are in [docs/next](docs/next/REPORT.md).
