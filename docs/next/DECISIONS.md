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
