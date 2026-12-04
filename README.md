# wrk. — personal workout tracker (native iOS, iPhone Duo)

A personal gym log for one person: no App Store, no account, no backend. Everything is stored on the iPhone with
SwiftData and works offline. Units are kg and cm.

## What's in it

- **Today** opens on the workout for the current weekday (Upper 1 on Sunday, Lower on Tuesday, Upper 2 on Thursday).
  On rest days it shows the next workout. Missed workouts from earlier this week are offered first, and any workout
  can be started by hand.
- **Workout logging**: a row per set with kg and reps, last session's numbers beside each set and prefilled in the
  inputs. Pull-Ups log reps with optional added (+) or assist (−) weight. Checking a set starts the rest timer
  (2:00 by default, ±15 s, skip) with a haptic, a notification when it ends, and a Live Activity on the Lock Screen
  and in the Dynamic Island. "Swap" switches to the listed alternative. Finish saves the session with its duration.
- **Double progression**: if every set reached the top of the rep range last time, the exercise shows
  "Increase weight" (tap it to add 2.5 kg to the remaining sets). If neither weight nor reps went up for 3 weeks,
  it shows "Stalled".
- **Records**: a heavier top set, or more reps at your heaviest weight, gets a PR badge, a particle burst and a
  success haptic. The summary after Finish shows duration, volume, sets and the new records.
- **Progress**: top-set weight and reps per exercise (Swift Charts, animated, scrub with haptic ticks), weekly body
  weight with start (57 kg) and goal (61 kg) lines, monthly waist (cm), monthly progress photos kept on the phone,
  workout history, and a weekly streak (3 sessions a week).
- **Protein**: daily counter with a 125 g target, +10/+25/+30 g, custom amounts, presets such as "3 eggs = 18 g",
  and a 7-day chart. Each day starts from zero.
- **Settings**: edit the program (workouts, days, exercises, alternatives, sets, rep ranges, max-reps, bodyweight),
  default rest, goals, reminders ("Sleep early, workout tomorrow" the evening before each workout day, and a weekly
  weigh-in), dark or system appearance, and export of all data as JSON or CSV.

Not included on purpose: calories, body fat, social features, accounts, ads, subscriptions.

## Design

Dark-first with one accent colour (volt green, `Shared/Brand.swift` and `AccentColor`), SF Pro rounded numerals that
scale with Dynamic Type, Liquid Glass for floating controls (tab bar, rest timer bar, buttons) and solid cards for
content. Every animation is a spring (`Theme.swift`); with Reduce Motion on, springs become short cross-fades and
the particle bursts are skipped. Haptics use `sensoryFeedback`: set done, PR, rest over, exercise change, chart scrub.
Starting a workout zooms from its card (`matchedTransitionSource` + `.navigationTransition(.zoom)`), and history rows
and photos zoom into their detail.

## iPhone Duo

Built with the iOS 27.1+ SDK so the Duo runs it full screen (an older SDK puts it in compatibility mode).
Deployment target is iOS 26 (Liquid Glass); the Duo APIs are used behind `#available(iOS 27.1, *)`.

| Posture | How it's detected | Workout screen | Progress screen |
|---|---|---|---|
| Folded (outer display) | compact width | one column, rest timer floating at the bottom for one-handed use | sections in one column |
| Unfolded, flat | regular width | exercise list on the left, set logging and the rest ring on the right | charts beside history |
| Half-open like a book | `GeometryProxy.reservedRegions(kind: .division)`, vertical fold | the same two panes, split exactly at the hinge | same |
| Half-open standing | division region, horizontal fold | current exercise and rest ring on the top half, logging controls on the bottom half | charts above, history below |

The workout lives in one app-level `WorkoutController`, so folding or unfolding mid-workout only changes the layout:
the current exercise, typed values and the running timer stay, and the change animates with a spring (shared
elements use `matchedGeometryEffect`). The workout is also saved to disk on every change, so it survives a relaunch.

Apple's guidance followed: [ReservedRegion](https://developer.apple.com/documentation/swiftui/reservedregion)
(divisions are only active when partially open; use system containers first, read regions only in custom layouts),
[ArrangementView](https://developer.apple.com/documentation/swiftui/arrangementview), and the Apple forum answer that
the hinge angle API should not drive layout.

To see each layout without the hardware, launch with `-posture single|side|stacked` (the screenshot tests do this).

## Building

The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```
brew install xcodegen
xcodegen generate
open Wrk.xcodeproj
```

Needs Xcode 27.1 or later. Targets: `Wrk` (app), `WrkLiveActivity` (rest timer Live Activity), `WrkTests`
(progression, schedule, streak, export), `WrkUITests` (screenshots of every screen and posture with demo data).

Without a Mac, `.github/workflows/ios.yml` does all of this on GitHub's Xcode 27 runner: generates the project, runs
the tests on the iPhone Duo simulator and a regular iPhone, exports screenshots, and builds unsigned `wrk.ipa` and
`wrk-no-live-activity.ipa`, plus `wrk-xcode-project.zip` (the generated project).

## Installing on your iPhone with your Apple ID (Windows PC)

1. Get `wrk.ipa` (from the workflow run's `wrk-ipa` artifact).
2. On the PC install **iTunes** and **iCloud** from apple.com (the downloads from Apple's site, not the Microsoft
   Store versions), then install **Sideloadly** from sideloadly.io.
3. Connect the iPhone with a cable, unlock it, and tap **Trust** on the phone.
4. Open Sideloadly, drag `wrk.ipa` into it, pick your iPhone, type your Apple ID, and press **Start**. Sideloadly
   uses the Apple ID only to make a free signing certificate.
5. On the iPhone: Settings → General → VPN & Device Management → your Apple ID → **Trust**. If iOS asks, turn on
   Settings → Privacy & Security → **Developer Mode** and restart.
6. Open **wrk.** and allow notifications (for the rest timer) when asked.

With a free Apple ID the install lasts 7 days. Before it runs out, install the new or same `wrk.ipa` again the same
way with the same Apple ID: your data stays, because the app keeps its bundle ID. Sideloadly can also refresh it
automatically while the PC and phone are on the same Wi-Fi.

If Sideloadly refuses the Live Activity extension, install `wrk-no-live-activity.ipa` instead: everything works,
the rest timer just has no Lock Screen view.

With a Mac: open `Wrk.xcodeproj`, pick your Apple ID team under Signing & Capabilities for `Wrk` and
`WrkLiveActivity`, choose your iPhone and press Run.
