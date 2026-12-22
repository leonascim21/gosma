# Running Gosma on a real iPhone

The simulator is fine for looking at the screens and for practice mode. A real duel needs iPhones: Screen Time doesn't count minutes in the simulator.

## What you need

- **A paid Apple Developer Program membership.** Free teams get neither Family Controls nor CloudKit ([Apple's table](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)).
- **Two iPhones on iOS 26**, each with a passcode and **its own iCloud account**. With the same account on both, the app thinks you are dueling yourself.

## First time in Xcode

1. Open `Gosma.xcodeproj`. Under **Signing & Capabilities**, choose your team for **both** targets: `Gosma` and `GosmaMonitor`.
2. If the identifier `com.leonascim.gosma` is taken, change it in both targets. The monitor's must stay the app's plus `.monitor`.
3. Check the capabilities. They are already in the `Config/` files, and automatic signing should register them:

   | Target | Capabilities |
   | --- | --- |
   | `Gosma` | Family Controls, App Groups, iCloud (CloudKit), Background Modes (Background fetch) |
   | `GosmaMonitor` | Family Controls, App Groups |

4. App Group, for both targets: `group.com.leonascim.gosma`. iCloud container, app only: `iCloud.com.leonascim.gosma`. If one shows up in red, click **+** and create it.
   If you rename them, also change `SharedStore.appGroup`, `CloudKitDuelService.containerID` and both `.entitlements` files.
5. Connect the iPhone, turn on **Developer Mode** (Settings > Privacy & Security) and run.

## Database (CloudKit)

Run from Xcode, the app uses the **Development** environment, which creates record types on first use. TestFlight and the App Store use **Production**, which creates nothing. Before distributing:

1. Create a duel from an Xcode build and join it with the second iPhone.
2. In the [CloudKit Console](https://icloud.developer.apple.com), open the container and check that the types `Duel` and `Fighter` exist, each with a `payload` field (Bytes).
3. Under **Security Roles**, check both types: *World* reads, *iCloud* creates, *Creator* writes. That is the default, and it's what stops one player from editing the other's health.
4. Click **Deploy Schema Changes**.

There are no indexes to create, and the schema doesn't change when the game gains accessories or rules.

## TestFlight and the App Store

The Family Controls capability that Xcode adds only covers development. To distribute, TestFlight included, the account holder must [request the distribution version](https://developer.apple.com/contact/request/family-controls-distribution) and wait for Apple's approval. That is **two requests**: `com.leonascim.gosma` and `com.leonascim.gosma.monitor`. Ask early. [Details](https://developer.apple.com/documentation/familycontrols/requesting-the-family-controls-entitlement).

**Settle this first:** section 3.3.3(P) of the [developer agreement](https://developer.apple.com/support/terms/) says usage data from Family Controls may not be shared beyond the individual and their device. Gosma tells a rival when you take a hit, which is derived from usage. Similar apps are on the App Store, but that is no guarantee. Describe exactly what is shared in the request and ask Apple in writing.

## iOS limits that affect the game

- **The app never knows which apps you picked.** iOS hands out anonymous tokens that only work on that iPhone. The rival can't see your list either.
- **iOS sometimes reports minutes that never happened.** Developers have reported this since iOS 26, with no confirmed fix ([Apple's forum](https://developer.apple.com/forums/thread/808470)). The game drops impossible reports and starts counting again, but it can't catch them all.
- **Restarting the count loses partial minutes.** That happens when access is removed and given back. Health already lost stays lost. The count also starts over at midnight.
- **The rival doesn't find out right away.** There is no server, so damage is only sent when the app opens or iOS wakes it up, and iOS doesn't promise when.
- **Cheating is possible.** A player can remove access or delete the app. The rival only sees that counting stopped after a sync, and never if the app was deleted.
- **Looking at an invite works without iCloud.** Creating, joining and syncing don't.
