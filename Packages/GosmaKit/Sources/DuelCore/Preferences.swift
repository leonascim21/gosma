import Foundation

/// The player's switches, both on until told otherwise. Kept in the App Group, because the extensions follow them too.
/// Launch arguments win: `-isSoundOn NO`.
public enum Preferences {
    public static var isSoundOn: Bool {
        get { isOn("isSoundOn") }
        set { store?.set(newValue, forKey: "isSoundOn") }
    }

    public static var areHapticsOn: Bool {
        get { isOn("areHapticsOn") }
        set { store?.set(newValue, forKey: "areHapticsOn") }
    }

    private static var store: UserDefaults? { UserDefaults(suiteName: SharedStore.appGroup) }

    private static func isOn(_ key: String) -> Bool {
        store?.object(forKey: key) == nil || store?.bool(forKey: key) == true
    }
}
