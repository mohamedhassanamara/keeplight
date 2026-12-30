# Report

30 December 2026, branch `feature/next-level`. Nothing was pushed or merged.

## 1. Before and after

| | Before | After |
|---|---|---|
| Today, day 30 | <img src="before/day30-today.jpg" width="200"> | <img src="after/day30-today.jpg" width="200"> |
| Today, before the quit day | <img src="before/before-today.jpg" width="200"> | <img src="after/before-today.jpg" width="200"> |
| Today, first day | <img src="before/day1-today.jpg" width="200"> | <img src="after/day1-today.jpg" width="200"> |
| Today, day 90 | <img src="before/day90-today.jpg" width="200"> | <img src="after/day90-today.jpg" width="200"> |
| SOS | <img src="before/day30-sos.jpg" width="200"> | <img src="after/day30-sos.jpg" width="200"> <img src="after/day30-focus.jpg" width="200"> |
| Slip | <img src="before/day30-slip.jpg" width="200"> | <img src="after/day30-slip.jpg" width="200"> <img src="after/day30-slip-done.jpg" width="200"> |
| Milestones | <img src="before/day30-milestones.jpg" width="200"> | <img src="after/day30-milestones.jpg" width="200"> <img src="after/day30-milestone.jpg" width="200"> |
| Insights | <img src="before/day30-insights.jpg" width="200"> | <img src="after/day30-insights.jpg" width="200"> <img src="after/day30-week.jpg" width="200"> |
| Settings | <img src="before/day30-settings.jpg" width="200"> | <img src="after/day30-settings.jpg" width="200"> |

New: [welcome](after/before-onboarding.jpg), [plan](after/day30-plan.jpg), [keeper](after/day30-keeper.jpg), [shop](after/day30-shop.jpg), [the coast after a year](after/day365-today.jpg).

Signature moments: [the storm breaks](recordings/sos-storm-breaks.mp4), [a place is reached](recordings/milestone.mp4), [a new rank](recordings/rank.mp4). The recordings have no sound.

## 2. What changed, and why

- **One world.** Everything is one coast: days thin the smog, cravings ridden out become lanterns, milestones are places on the shore.
- **Today** showed seven facts. It now shows the days, one thing to do, and SOS.
- **SOS** starts with breathing, not with a question, and works before setup is finished. Seven tools, switchable at any time. The end asks how it is instead of declaring success.
- **Slips** change the plan, and take nothing away. The total of days can no longer go down.
- **Before the quit day** there is now something to do.
- **Cut:** the seconds counter, the percentage ring, two of the four focus games, automatic playing of the voice note, the Save button in Settings, and the debug button that wrote fake events into the real database.
- **Restructured:** Log became "Something already happened" on Today plus the history in Patterns; the wishlist became one savings goal at a time.
- **Website:** outside your brief, so I left its design. I corrected claims that were no longer true ("a timer that never resets"), and changed colours, icon and the picture.

All choices with reasons: [DECISIONS.md](DECISIONS.md).

## 3. Scores

From **4.6** to about **9** by my own judgement ([REVIEW.md](REVIEW.md)). No user has tried it yet.

**Weakest part: feel.** Vibration, sound and light are timed from one clock in the code, but nobody has held it yet. I also cannot hear: the sounds and the guide were checked by measurement, not by ear.

## 4. Bugs found and fixed

In the old app:

- Before the quit day it said "Day 1, 00:00:00".
- The voice note could play out loud in silent mode.
- A debug button wrote 90 days of made-up events into the real database.
- SOS always logged "resisted" after three minutes, without asking.
- Health milestones ignored slips, so they could be untrue for the user.
- Patterns named a "most cravings" hour after a single craving.
- The plan made after a slip was a fixed sentence that was never saved.
- Circle, countdown and vibration in breathing ran on separate timers.
- The launch screen flashed white.

In my own new version, found while checking it:

- The new lantern at the end of SOS was hidden by the panel.
- On small phones the safety line in SOS was out of sight.
- A place showed the date the app was opened, not the date it was reached.
- SOS offered tools that had nothing in them.
- VoiceOver read whole cards as part of a text field.

## 5. Not finished, or not verified

**Checked:** `flutter analyze` without issues; 32 tests (days, money, migrations from old databases with data, backup and restore, forecast, reminders, XP); iPhone 17 and 17 Pro Max simulators, a 320 × 568 layout, 1.8× text, right to left, light and dark; onboarding to 34 scheduled reminders; the small iPhone widget opening SOS from a closed app; the Android quick tile opening SOS on an emulator; the iOS release build (26.8 MB, unsigned) and the Android debug build.

**Not checked on any real phone:**

- Your own data. The migration is tested with databases made from the old schemas, not with a copy of yours.
- SOS within one second. The first frame came 0.4 to 0.9 seconds after the app's code started, in a slow debug build on a quiet Mac, and up to 1.7 seconds when the Mac was busy. System start time comes on top. A release build should be faster, but I did not measure one.
- Smoothness in profile mode, battery use, and Low Power Mode.
- Vibration, sound, silent switch, camera, microphone, Face ID, choosing a contact, calling.
- Siri, the Action button, the Lock Screen widgets, the Control Center button and the Android widget. They build, but I did not try them.
- VoiceOver by ear. I read the labels, I did not listen.

**Limits:** English only. The recorded guide would need new recordings per language. The US number 911 is in the app but its official page refused my request, so it has no opened source. The trial behind "Notice it" is cited from your brief; I did not open it.

## 6. What needs your hands

**Signing.** Open `ios/Runner.xcworkspace`. For the targets **Runner** and **InterceptWidgets**, check *Signing & Capabilities*: your team, and the App Group `group.com.mhamara.intercept` ticked. Xcode creates the group and the widget's profile. Without the group the app works, but the widgets show no numbers. For Android, a release needs your own signing key.

**Checklist on your iPhone**

1. **Back up first.** The app you have now cannot export. Connect the iPhone to the Mac and make an encrypted backup in Finder. If you installed it with Xcode, also open *Window → Devices and Simulators*, choose Intercept, and *Download Container*.
2. Note your quit date, number of slips and photos.
3. **Do not delete the old app.** Run the new one over it, in Release mode, with the same bundle id.
4. Open it. Compare quit date, slips, photos and voice note with your notes.
5. Settings → Backup: save a backup file, and keep it outside the phone.
6. Close the app fully. Open it and tap *I have a craving*. Count: is help there within a second?
7. Stay for three minutes. Do light, vibration, voice and breath feel like one thing?
8. Switch the silent switch on and repeat: no app sounds, but vibration.
9. Try every tool. Hold the light, and let go.
10. End once with *Still strong*, once with *It passed*. Watch the lantern land.
11. Add the Home Screen and Lock Screen widgets. Close the app and tap each one.
12. Say "Open Intercept SOS" to Siri, and put the shortcut on the Action button.
13. Take a photo at a place, turn on Face ID, and check that the photo is not in your gallery.
14. Turn on reminders. Check that the next one arrives and says nothing about smoking.
15. Turn on VoiceOver, then Reduce Motion, then the largest text, and go once through SOS.

## 7. Merge

```bash
git checkout main && git merge --no-ff feature/next-level
```

Your repository has no remote. If you add one later, a push of `main` also publishes the website through its workflow.
