import Foundation

protocol PreferenceStoreProtocol {
    func loadPreferences() -> [NotificationPreference]
    func savePreferences(_ preferences: [NotificationPreference])
}

final class UserDefaultsPreferenceStore: PreferenceStoreProtocol {
    private let key = "notification_preferences"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadPreferences() -> [NotificationPreference] {
        guard
            let data = defaults.data(forKey: key),
            let savedMap = try? JSONDecoder().decode([String: Bool].self, from: data)
        else {
            return NotificationPreference.defaults
        }

        return AlertType.allCases.map { type in
            NotificationPreference(type: type, isEnabled: savedMap[type.rawValue] ?? true)
        }
    }

    func savePreferences(_ preferences: [NotificationPreference]) {
        let map = Dictionary(uniqueKeysWithValues: preferences.map { ($0.type.rawValue, $0.isEnabled) })
        guard let data = try? JSONEncoder().encode(map) else { return }
        defaults.set(data, forKey: key)
    }
}
