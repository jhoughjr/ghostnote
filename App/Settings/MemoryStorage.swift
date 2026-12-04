/// The memory storage keeps the settings until the app ends, so a check leaves no preferences behind.
@MainActor
final class MemoryStorage: SettingsStorage {
    private var values: [String: String] = [:]

    func string(forKey key: String) -> String? {
        self.values[key]
    }

    func set(_ value: String?, forKey key: String) {
        self.values[key] = value
    }
}
