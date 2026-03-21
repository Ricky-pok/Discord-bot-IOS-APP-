import Foundation

struct NotificationPreference: Identifiable, Equatable {
    let type: AlertType
    var isEnabled: Bool

    var id: AlertType { type }
}

extension NotificationPreference {
    static let defaults: [NotificationPreference] = AlertType.allCases.map {
        NotificationPreference(type: $0, isEnabled: true)
    }
}
