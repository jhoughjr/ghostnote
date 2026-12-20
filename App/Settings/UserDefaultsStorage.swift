import Foundation

/// The user defaults storage keeps the settings in the app's preferences.
@MainActor
final class UserDefaultsStorage: SettingsStorage {
    private let defaults = UserDefaults.standard

    func string(forKey key: String) -> String? {
        self.defaults.string(forKey: key)
    }

    func set(_ value: String?, forKey key: String) {
        self.defaults.set(value, forKey: key)
    }
}
