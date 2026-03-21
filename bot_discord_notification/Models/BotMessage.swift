import Foundation

struct BotMessage: Identifiable, Equatable, Decodable {
    let id: String
    let type: AlertType
    let title: String
    let body: String
    let source: String?
    let createdAt: Date

    var receivedAt: Date { createdAt }
}
