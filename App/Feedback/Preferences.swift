import Foundation

/// The player's switches, both on until told otherwise. Launch arguments win: `-isSoundOn NO`.
enum Preferences {
    static var isSoundOn: Bool {
        get { isOn("isSoundOn") }
        set { UserDefaults.standard.set(newValue, forKey: "isSoundOn") }
    }

    static var areHapticsOn: Bool {
        get { isOn("areHapticsOn") }
        set { UserDefaults.standard.set(newValue, forKey: "areHapticsOn") }
    }

    private static func isOn(_ key: String) -> Bool {
        UserDefaults.standard.object(forKey: key) == nil || UserDefaults.standard.bool(forKey: key)
    }
}
