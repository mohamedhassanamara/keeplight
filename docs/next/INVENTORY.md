# Inventory: Intercept before "next level"

Read from the code and run on an iPhone 17 simulator (iOS 27.2) with six demo profiles, 30 December 2026.
Images are in `docs/next/before/`.

| Feature | State | Notes |
|---|---|---|
| Onboarding, 5 steps | Works | A form. No way to get help before finishing it. Quit time can only be now or in the past, so nobody can prepare for a quit date. |
| Settings | Works | One long form with a Save button at the bottom. |
| Dashboard | Works | Timer, avoided, money, dial, next milestone, SOS, tip: seven things compete. Before the quit date it says "Day 1 · 00:00:00". Shows a crossed-out cigarette icon, which is a smoking cue. |
| SOS, 180 s | Works | Fixed order: breathe 60 s, focus 75 s, voice 45 s. No way to change tool. Opening it from a cold start waits for the database. |
| SOS: breathing with haptics | Partly | One tap per step from its own timer chain, so circle, countdown and haptics can drift apart. No dizziness or driving advice. |
| SOS: focus games | Works | Colours, Numbers, Bubbles, Echo. Colours depends on colour vision alone. A wrong answer gives a heavy buzz and red text. |
| SOS: voice note | Works | Plays by itself, out loud, even in silent mode. Embarrassing in public. |
| SOS: hold anchor | Works | Optional. Release gives the heaviest haptic in the app, which feels like failing. The end screen counts "Anchor released 3 times". |
| SOS result | Partly | Always logs "resisted" at 3:00, without asking. Leaving early logs nothing. |
| Milestones | Works | Ten cards that look alike. The clock ignores slips, so the health claims can be untrue for the user. |
| Milestone selfies | Works | Private folder. No comparison, no guide, no lock. |
| Wishlist | Works | At the bottom of Milestones. Nothing happens when an item is reached. |
| Log | Works | "I resisted" with undo, "I slipped". |
| Slip debrief | Partly | Kind words, but the "plan for next time" is a fixed sentence that is never saved. |
| Insights | Partly | Trend and hours. Names a "most cravings" hour from a single craving. Trigger is asked only for slips, so there is no trigger pattern. |
| Forecast | Missing | Only fixed daily reminders at times the user typed in. |
| Notifications | Works | Danger windows, 10 minutes before. The text says "craving wave" on the lock screen. No quiet hours, no limit. |
| Quit plan, reasons, if–then plans, contact | Missing | |
| Lessons, check-ins, weekly story | Missing | 14 one-line tips. |
| Game layer, companion | Missing | |
| Widgets, shortcuts | Missing | |
| Export, restore | Missing | The React Native version had an export; the port lost it. Deleting the app loses everything. |
| Localisation | Missing | Text is in the widgets. |
| Light theme | Missing | |
| Sound, guided voice | Missing | |
| Demo data | Risky | A debug button wrote 90 days of fake events **into the real database**. Removed. |

## Data that must survive

- SQLite `intercept.db`, version 2: `settings`, `events`, `milestone_selfies`, `wishlist`.
- `Documents/selfies/*` and `Documents/voice/*`, referenced by relative paths.
- Milestones a user already unlocked under the old clock.

## What is good and stays

`provider`, `go_router` and `sqflite`; the rule that only the store talks to the repository; pure Dart rules in `domain/`; relative media paths; copy that never blames.
