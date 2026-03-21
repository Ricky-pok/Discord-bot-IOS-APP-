import Foundation

enum AlertType: String, CaseIterable, Identifiable, Codable {
    case doubleCoins = "doublecoins"
    case pvpNormal = "pvp_normal"
    case plasmaEvent = "plasma_event"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .doubleCoins: return "Double Coins"
        case .pvpNormal: return "PvP Arena"
        case .plasmaEvent: return "Plasma Events"
        }
    }

    var subtitle: String {
        switch self {
        case .doubleCoins: return "Warn me before Double Coins goes live."
        case .pvpNormal: return "Notify me when the AntiMatter arena opens."
        case .plasmaEvent: return "Ping me when Plasma Corp events start."
        }
    }
}
