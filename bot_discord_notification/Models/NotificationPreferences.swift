import Foundation

struct NotificationPreferences: Codable, Equatable {
    var enabledAlertTypes: Set<AlertType>

    static let `default` = NotificationPreferences(
        enabledAlertTypes: Set(AlertType.allCases)
    )

    func isEnabled(for type: AlertType) -> Bool {
        enabledAlertTypes.contains(type)
    }
}
