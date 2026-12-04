/// A settings storage keeps the app's settings as strings under keys.
/// It is main actor only, and a launch under `GHOSTNOTE_HOME` uses the one that keeps nothing on disk.
@MainActor
protocol SettingsStorage: AnyObject {
    func string(forKey key: String) -> String?
    func set(_ value: String?, forKey key: String)
}
