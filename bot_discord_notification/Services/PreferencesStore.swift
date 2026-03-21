import Foundation

protocol PreferencesStoreProtocol {
    func loadPreferences() -> NotificationPreferences
    func savePreferences(_ preferences: NotificationPreferences)
}

final class UserDefaultsPreferencesStore: PreferencesStoreProtocol {
    private let defaults: UserDefaults
    private let key = "notificationPreferences"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadPreferences() -> NotificationPreferences {
        guard let data = defaults.data(forKey: key),
              let preferences = try? JSONDecoder().decode(NotificationPreferences.self, from: data) else {
            return .default
        }

        return preferences
    }

    func savePreferences(_ preferences: NotificationPreferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: key)
    }
}
