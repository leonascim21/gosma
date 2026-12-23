import DuelCore
import Foundation
import SlimeKit
import SwiftUI

guard CommandLine.arguments.count > 1 else {
    print("usage: slime-snapshots <output-directory> [sheet ...]")
    exit(64)
}
let directory = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)
let wanted = Set(CommandLine.arguments.dropFirst(2))
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

@MainActor
func sheet(_ name: String, columns: Int, cell: CGSize = CGSize(width: 200, height: 220), _ cells: @MainActor () -> [Cell]) throws {
    guard wanted.isEmpty || wanted.contains(name) else { return }
    try write(ContactSheet(columns: columns, cellSize: cell, cells: cells()), to: directory.appending(path: "\(name).png"))
}

try sheet("colors", columns: 4) {
    SlimeColor.allCases.map { Cell($0.rawValue, SlimeStill(look: SlimeLook(color: $0), seconds: 0.2)) }
}
/// One accessory up close: at rest, squashed, leaning, in the air, melted, and on every other goo.
@MainActor
func study(_ name: String, _ look: @escaping (SlimeColor) -> SlimeLook) throws {
    guard wanted.contains(name) else { return }
    try sheet(name, columns: 3, cell: CGSize(width: 360, height: 380)) {
        let poses: [(SlimeMood, Double, Double)] = [(.idle, 0, 0.2), (.happy, 0.6, 0.15), (.attacking, 1, 0.9), (.hurt, -0.6, 1), (.victorious, 0, 0.52), (.knockedOut, 0, 1.5)]
        return poses.enumerated().map { index, pose in
            Cell("\(pose.0)", SlimeStill(look: look(SlimeColor.allCases[(index * 3) % 8]), mood: pose.0, facing: pose.1, seconds: pose.2))
        }
    }
}
for hat in SlimeHat.allCases { try study("study-\(hat)") { SlimeLook(color: $0, hat: hat) } }
for item in SlimeEyewear.allCases.dropFirst() { try study("study-\(item)") { SlimeLook(color: $0, eyewear: item) } }
for item in SlimeNeckwear.allCases.dropFirst() { try study("study-\(item)") { SlimeLook(color: $0, neckwear: item) } }

try sheet("moods", columns: 4) {
    SlimeMood.allCases.enumerated().map { index, mood in
        Cell("\(mood)", SlimeStill(look: SlimeLook(color: SlimeColor.allCases[index]), mood: mood, facing: mood == .attacking ? 1 : 0,
                                   seconds: mood == .victorious ? 0.52 : 1.2))
    }
}
try sheet("hats", columns: 4) {
    SlimeHat.allCases.dropFirst().enumerated().map { index, hat in
        Cell(hat.rawValue, SlimeStill(look: SlimeLook(color: SlimeColor.allCases[(index + 1) % 8], hat: hat), seconds: 0.2))
    }
}
try sheet("eyewear-neckwear", columns: 5) {
    SlimeEyewear.allCases.dropFirst().enumerated().map { index, item in
        Cell(item.rawValue, SlimeStill(look: SlimeLook(color: SlimeColor.allCases[(index + 3) % 8], eyewear: item), seconds: 0.2))
    } + SlimeNeckwear.allCases.dropFirst().enumerated().map { index, item in
        Cell(item.rawValue, SlimeStill(look: SlimeLook(color: SlimeColor.allCases[(index * 2 + 5) % 8], neckwear: item), seconds: 0.2))
    }
}
try sheet("combos", columns: 5) {
    let looks = [
        SlimeLook(color: .grape, hat: .crown, eyewear: .sunglasses, neckwear: .medal),
        SlimeLook(color: .mint, hat: .wizard, eyewear: .roundGlasses, neckwear: .scarf),
        SlimeLook(color: .bubblegum, hat: .bow, eyewear: .heartGlasses, neckwear: .bell),
        SlimeLook(color: .sky, hat: .beanie, eyewear: .monocle, neckwear: .bowtie),
        SlimeLook(color: .cherry, hat: .partyHat, eyewear: .eyepatch, neckwear: .bowtie),
        SlimeLook(color: .lemon, hat: .headphones, eyewear: .sunglasses, neckwear: .bell),
        SlimeLook(color: .lime, hat: .sprout, eyewear: .roundGlasses, neckwear: .bowtie),
        SlimeLook(color: .tangerine, hat: .halo, eyewear: .heartGlasses, neckwear: .medal),
        SlimeLook(color: .cherry, hat: .bow, eyewear: .monocle, neckwear: .scarf),
        SlimeLook(color: .lemon, hat: .wizard, eyewear: .eyepatch, neckwear: .scarf),
    ]
    return looks.enumerated().map { index, look in
        let mood = SlimeMood.allCases[index % SlimeMood.allCases.count]
        return Cell("\(look.hat) \(look.eyewear) \(look.neckwear) \(mood)",
                    SlimeStill(look: look, mood: mood, facing: index.isMultiple(of: 2) ? 0.6 : -0.6, seconds: 1.4))
    }
}
try sheet("vitality", columns: 5) {
    [1.0, 0.75, 0.5, 0.25, 0.05].map { vitality in
        Cell("\(Int(vitality * 100))%", SlimeStill(look: SlimeLook(color: .mint, hat: .crown), mood: vitality < 0.3 ? .worried : .idle,
                                                    vitality: vitality, seconds: 1))
    }
}

let grape = ArenaFighter(look: SlimeLook(color: .grape, hat: .crown))
let mint = ArenaFighter(look: SlimeLook(color: .mint, hat: .beanie, neckwear: .bowtie), vitality: 0.6)
let beats = [0.0, 0.15, 0.26, 0.36, 0.5, 0.64, 0.71, 0.8, 0.86, 0.94, 1.04, 1.15, 1.26, 1.4, 1.6, 1.95]

func filmstrip(_ attacker: ArenaSide, isKnockout: Bool, isCalm: Bool = false, times: [Double] = beats) -> [Cell] {
    times.map { time in
        Cell("\(time) s", ArenaStill(left: grape, right: mint, attack: ArenaAttack(id: "film", attacker: attacker, isKnockout: isKnockout),
                                     seconds: time, isCalm: isCalm))
    }
}
let screen = CGSize(width: 390, height: 300)
try sheet("attack-left", columns: 4, cell: screen) { filmstrip(.left, isKnockout: false) }
try sheet("attack-right", columns: 4, cell: screen) { filmstrip(.right, isKnockout: false) }
try sheet("knockout-left", columns: 4, cell: screen) { filmstrip(.left, isKnockout: true, times: beats + [2.1, 2.35, 2.6, 3]) }
try sheet("knockout-right", columns: 4, cell: screen) { filmstrip(.right, isKnockout: true, times: beats + [2.1, 2.35, 2.6, 3]) }
try sheet("reduced-motion", columns: 4, cell: screen) {
    filmstrip(.left, isKnockout: false, isCalm: true, times: [0, 0.2, 0.31, 0.4, 0.5, 0.65, 0.8, 1.1])
        + filmstrip(.left, isKnockout: true, isCalm: true, times: [0.31, 0.45, 0.7, 1.2])
}
try sheet("icons", columns: 6, cell: CGSize(width: 90, height: 90)) {
    SlimeHat.allCases.dropFirst().map { Cell($0.rawValue, AccessoryIcon(hat: $0)) }
        + SlimeEyewear.allCases.dropFirst().map { Cell($0.rawValue, AccessoryIcon(eyewear: $0)) }
        + SlimeNeckwear.allCases.dropFirst().map { Cell($0.rawValue, AccessoryIcon(neckwear: $0)) }
}
if wanted.isEmpty || wanted.contains("AppIcon") {
    try write(IconStill(look: SlimeLook(color: .grape)).frame(width: 1024, height: 1024), to: directory.appending(path: "AppIcon.png"), scale: 1)
}
try sheet("touch", columns: 6) {
    let cell = CGSize(width: 200, height: 220), look = SlimeLook(color: .cherry, hat: .bow)
    func strip(_ name: String, _ start: CGPoint, _ move: CGSize, lift: Double, _ times: [Double]) -> [Cell] {
        times.map { Cell("\(name) \($0) s", TouchStill(look: look, size: cell, from: start, by: move, lift: lift, seconds: $0)) }
    }
    return strip("pull side", CGPoint(x: 155, y: 140), CGSize(width: 55, height: -25), lift: 0.4, [0.05, 0.25, 0.39, 0.46, 0.55, 0.8])
        + strip("drag face", CGPoint(x: 100, y: 130), CGSize(width: -40, height: -40), lift: 0.4, [0.05, 0.25, 0.39, 0.46, 0.55, 0.8])
        + strip("tap", CGPoint(x: 100, y: 130), .zero, lift: 0.08, [0.05, 0.12, 0.18, 0.28, 0.45, 1.6])
}
