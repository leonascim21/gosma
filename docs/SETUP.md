# Running Gosma on a real iPhone

The simulator is fine for looking at the screens and for practice mode. It also blocks apps and runs the countdown: launch a Debug build with `-screen live` for a duel against nobody. A real duel needs iPhones: Screen Time doesn't count minutes in the simulator.

## What you need

- **A paid Apple Developer Program membership.** Free teams get neither Family Controls nor CloudKit ([Apple's table](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)).
- **Two iPhones on iOS 26**, each with a passcode and **its own iCloud account**. With the same account on both, the app thinks you are dueling yourself.

## First time in Xcode

1. Open `Gosma.xcodeproj`. Under **Signing & Capabilities**, choose your team for **all five** targets.
2. If the identifier `com.leonascim.gosma` is taken, change it in every target. The extensions' must stay the app's plus `.monitor`, `.blockscreen`, `.blockactions` and `.widgets`.
3. Check the capabilities. They are already in the `Config/` files, and automatic signing should register them:

   | Target | Capabilities |
   | --- | --- |
   | `Gosma` | Family Controls, App Groups, iCloud (CloudKit), Background Modes (Background fetch) |
   | `GosmaMonitor`, `GosmaBlockScreen`, `GosmaBlockActions` | Family Controls, App Groups |
   | `GosmaWidgets` | App Groups |

4. App Group, for every target: `group.com.leonascim.gosma`. iCloud container, app only: `iCloud.com.leonascim.gosma`. If one shows up in red, click **+** and create it.
   If you rename them, also change `SharedStore.appGroup`, `CloudKitDuelService.containerID` and the `.entitlements` files.
5. Connect the iPhone, turn on **Developer Mode** (Settings > Privacy & Security) and run.

## Database (CloudKit)

Run from Xcode, the app uses the **Development** environment, which creates record types on first use. TestFlight and the App Store use **Production**, which creates nothing. Before distributing:

1. Create a duel from an Xcode build and join it with the second iPhone.
2. In the [CloudKit Console](https://icloud.developer.apple.com), open the container and check that the types `Duel` and `Fighter` exist, each with a `payload` field (Bytes).
3. Under **Security Roles**, check both types: *World* reads, *iCloud* creates, *Creator* writes. That is the default, and it's what stops one player from editing the other's health.
4. Click **Deploy Schema Changes**.

There are no indexes to create, and the schema doesn't change when the game gains accessories or rules.

## TestFlight and the App Store

The Family Controls capability that Xcode adds only covers development. To distribute, TestFlight included, the account holder must [request the distribution version](https://developer.apple.com/contact/request/family-controls-distribution) and wait for Apple's approval. That is **four requests**: `com.leonascim.gosma` and the same plus `.monitor`, `.blockscreen` and `.blockactions`. Ask early. [Details](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement).

**Settle this first:** section 3.3.3(P) of the [developer agreement](https://developer.apple.com/support/terms/) says usage data from Family Controls may not be shared beyond the individual and their device. Gosma tells a rival when you take a hit, which is derived from usage. Similar apps are on the App Store, but that is no guarantee. Describe exactly what is shared in the request and ask Apple in writing.

## Check on a real iPhone

The simulator can't count minutes or show how all of this fits together:

1. Start a duel, open a chosen app, and tap **Open anyway**. From iOS 26.5 Gosma opens by itself; before that, a notification leads there.
2. Confirm. The countdown shows up, and the app opens without a block.
3. Use up part of the timer, leave, and come back within the cooldown: the countdown goes on from where it was. After the whole cooldown it is full again.
4. Stay in until the hit: the app is blocked again.
5. Leave without telling anyone: the apps are blocked again about four minutes after the last minute of use.
6. Set up both Shortcuts automations from the duel's menu and repeat. The guide's steps were written from published guides for iOS 26 and 27, so compare them with what Shortcuts shows.
7. Play a practice duel: the simulator has no haptics. Each hit is felt as it lands, every button is felt a little, and all sound stops when the phone is on silent.
8. Start music in another app and come back: it goes on, and Gosma's own music stays out of its way until it ends. Take a call, and plug in headphones: Gosma's music comes back by itself. Pull them out: it stops, and starts again once you leave Gosma and come back.

## iOS limits that affect the game

- **iOS never says when someone leaves an app.** Gosma notices when the minutes stop coming, so for a few minutes after leaving, the apps open without asking. The Shortcuts automations close that gap.
- **The countdown runs by the clock.** iOS lets nobody update it while Gosma is closed, so without the automations it keeps going after you leave. The hit itself only counts real use.
- **Control Center can look like leaving.** Shortcuts reports it as closing the app, so the countdown may stand still while the minutes still count.

- **The app never knows which apps you picked.** iOS hands out anonymous tokens that only work on that iPhone. The rival can't see your list either.
- **iOS sometimes reports minutes that never happened.** Developers have reported this since iOS 26, with no confirmed fix ([Apple's forum](https://developer.apple.com/forums/thread/808470)). The game drops impossible reports and starts counting again, but it can't catch them all.
- **Restarting the count loses partial minutes.** That happens when access is removed and given back. Health already lost stays lost.
- **The rival doesn't find out right away.** There is no server, so damage is only sent when the app opens or iOS wakes it up, and iOS doesn't promise when.
- **Cheating is possible.** A player can remove access or delete the app. The rival only sees that counting stopped after a sync, and never if the app was deleted.
- **Looking at an invite works without iCloud.** Creating, joining and syncing don't.
