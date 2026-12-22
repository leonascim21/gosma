import DuelCore

extension SlimeColor {
    var name: String {
        switch self {
        case .grape: "Grape"
        case .bubblegum: "Bubblegum"
        case .cherry: "Cherry"
        case .tangerine: "Tangerine"
        case .lemon: "Lemon"
        case .lime: "Lime"
        case .mint: "Mint"
        case .sky: "Sky"
        }
    }
}

extension SlimeHat {
    var name: String {
        switch self {
        case .none: "None"
        case .sprout: "Sprout"
        case .crown: "Crown"
        case .partyHat: "Party hat"
        case .beanie: "Beanie"
        case .wizard: "Wizard hat"
        case .bow: "Bow"
        case .halo: "Halo"
        case .headphones: "Headphones"
        }
    }
}

extension SlimeEyewear {
    var name: String {
        switch self {
        case .none: "None"
        case .roundGlasses: "Round glasses"
        case .sunglasses: "Sunglasses"
        case .heartGlasses: "Heart glasses"
        case .monocle: "Monocle"
        case .eyepatch: "Eye patch"
        }
    }
}

extension SlimeNeckwear {
    var name: String {
        switch self {
        case .none: "None"
        case .bowtie: "Bow tie"
        case .scarf: "Scarf"
        case .medal: "Medal"
        case .bell: "Bell"
        }
    }
}
