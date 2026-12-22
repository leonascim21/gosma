# Gosma

A screen-time duel for iPhone. Invite a friend, pick the apps you want to use less, and every few minutes you spend in them costs your slime health. When you come back, the other slime jumps on yours. Last slime standing wins.

## Try it

Open `Gosma.xcodeproj` in Xcode 27, choose an iOS 26 simulator, and run. **Practice** plays a full duel against a bot, with no account or second phone. Real duels need two iPhones and some setup: see [docs/SETUP.md](docs/SETUP.md).

## How it's built

| Where | What |
| --- | --- |
| `App/` | SwiftUI screens, duel state and sync |
| `MonitorExtension/` | Woken by Screen Time at each usage mark, records the hits |
| `Packages/GosmaKit/DuelCore` | Rules, hits, replay order, invite codes |
| `Packages/GosmaKit/SlimeKit` | Soft-body slimes, accessories and the attack, drawn with SwiftUI Canvas |
| `Packages/GosmaKit/DuelCloud` | Duels in the CloudKit public database |

Run the tests with `swift test` in `Packages/GosmaKit`.
