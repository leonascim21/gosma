# Gosma

A screen-time duel for iPhone. Invite a friend, pick the apps you want to use less, and every few minutes you spend in them costs your slime health. The apps stay blocked until you say you really want in, and then a countdown on the Lock Screen shows when the next hit lands. Leaving doesn't reset it; a long enough break does. When you come back, the other slime jumps on yours. Last slime standing wins.

## Try it

Open `Gosma.xcodeproj` in Xcode 27, choose an iOS 26 simulator, and run. **Practice** plays a full duel against a bot, with no account or second phone. Real duels need two iPhones and some setup: see [docs/SETUP.md](docs/SETUP.md).

## How it's built

| Where | What |
| --- | --- |
| `App/` | SwiftUI screens, duel state and sync, music, sound and haptics |
| `MonitorExtension/` | Woken by Screen Time at each minute of use, records the hits |
| `ShieldConfigExtension/`, `ShieldActionExtension/` | The screen over a blocked app, and its buttons |
| `Widgets/` | The countdown on the Lock Screen and in the Dynamic Island |
| `Shared/` | Blocking and counting, and the countdown, for whoever needs them |
| `Packages/GosmaKit/DuelCore` | Rules, the damage timer, hits, replay order, invite codes |
| `Packages/GosmaKit/SlimeKit` | Soft-body slimes, accessories and the attack, drawn with SwiftUI Canvas |
| `Packages/GosmaKit/slime-sounds` | The sounds, made in code |
| `Packages/GosmaKit/DuelCloud` | Duels in the CloudKit public database |
| `site/` | The landing page: plain HTML, CSS and JavaScript, with SlimeKit's slimes redrawn on a web canvas |

Run the tests with `swift test` in `Packages/GosmaKit`. From there too, `swift run slime-sounds ../../App/Resources/Sounds` renders the sounds and the music again.

The landing page has nothing to build. Serve it with `python3 -m http.server -d site` and open http://localhost:8000. The App Store links in `site/index.html` are placeholders.
