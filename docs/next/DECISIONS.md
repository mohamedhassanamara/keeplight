# Decisions

1. **Git.** The Flutter folder had no repository. I created a local one with the snapshot on `main` and work on `feature/next-level`. No remote. `/Users/hassan/AllProjects/intercept` is the React Native version and was not touched.
2. **Stack kept**: provider, go_router, sqflite, just_audio. None of them blocks the goal.
3. **Demo profiles** use their own database file, their own media folder and no notifications. They are chosen by a control file that `tool/screens.sh` writes into the simulator, and exist only in debug builds. The old button that added fake events to the real database is gone.
4. **A smoke-free day counts when it is over.** If today counted from the morning, logging a slip would make the total go down. The first day shows hours, never "0 days".
5. **The total is also protected by its highest value**, because a slip logged for an earlier day would otherwise lower it.
6. **Milestones earned under the old clock stay earned.** The first start after the update records them before the new clock is used.
7. **SOS is amber, not red.** Red raises the alarm that SOS should lower.
8. **The voice note no longer plays by itself.** It is private and used to play out loud even in silent mode. It is one tap.
9. **No CDC claims**: the site refused automated access. NHS and WHO cover every milestone.
10. **Localisation** follows Holdfast: the English sentence is the key, `tool/l10n.dart` collects them into `assets/l10n/en.json`, longer content is in `assets/content/<language>/`.
11. **Cravings logged before the update** give a one-time welcome of 10 XP each, 900 at most, so an existing user does not start as a beginner and does not skip the ranks either.
12. **Backups by the system**: Android's automatic cloud backup is off. On iOS the app's data is part of the phone's own backup, as for any app; About says so. The export file is the way to move everything by hand.
13. **Sound**: app sounds and the guide respect the silent switch. A recording the user made plays aloud when they press play, because they asked for it.
14. **Two focus games instead of four.** Signal flags (the Stroop task, with a shape for every colour) and the lantern row. Two good ones beat four thin ones.
15. **Nothing outside the app names smoking**: widgets, shortcuts and reminders say "Open the light" or similar, unless the user allows clear reminder texts.
16. **Leaving SOS after 40 seconds** asks the one question first; before that it simply closes. A craving is never lost, and nobody is held.
17. **Quests are fixed for the day** once drawn, so the list does not change under the user's finger.
18. **Practice** opens the same SOS without logging, XP for a craving, or a lantern.
19. **The recorded guide speaks English only.** In other languages the captions are translated and the voice stays off until lines are recorded.
20. **Breathe is always first in SOS** because it works without reading. What helped this person comes next; a check mark shows the best two after five uses.
21. **Weeks are compared only when finished**, so a Tuesday never looks like a triumph over last week.
22. **Emergency numbers** are listed only for regions where an official page was opened; everywhere else a directory link is offered. Details in `HEALTH_SOURCES.md`.
23. **Notification permission** is asked only when reminders are switched on, never as a surprise.
24. **The end of SOS** steps back from the lamp to show the whole shore. The optional questions come after the lantern has landed, so they do not cover it.
25. **The name is Keeplight** (30 December 2026, Hassan's choice). The old version was never used for real, so the app ID, App Group, link scheme and package changed too: `com.mhamara.keeplight`. It installs next to an old Intercept, not over it. The project folder is `keeplight-app`.
26. **The smoke-free percentage is back** (31 December 2026, Hassan's wish), as a second line under the days, after a slip and in Patterns. The rule is in `lib/domain/share.dart`: cigarettes smoked out of those the old habit would have been. The first two in any seven days count as they are; from the third on each weighs more than the one before, measured against four usual weeks, 20 points at most, fading over 28 days. The extra is our own warning sign, not a medical measure, and the app says how it works. It rounds down, so 100% means none logged. Below 50%, and when smoking is back on most days, Today and the slip screen leave it out and offer a new date instead.
27. **The coast has its own page** (`/coast`): full screen, a timeline and playback from the first day. Past days are worked out from the log, so nothing new is stored. The lighthouse, coast style and hour are always today's. With Reduce Motion, playback goes from one return to the next with a fade.
28. **More to do with the hands in SOS** (1 January 2027, Hassan's wish). Seven new activities: foam, sand, window, stars, stones, lamp and pairs; the two focus games have their own tabs. This replaces decision 14. Each uses a different movement, none can be lost, and none keeps a score over time. A swipe anywhere outside the play area goes to the next tab and loops round; holding the breath pad never changes it. Breathe stays first and Call stays among the first tabs. Lines about the storm are now said above the panel, so nothing under the finger moves. With Reduce Motion, tabs do not slide, drawings fade instead of being washed away, and the lamp stops when it is let go.
