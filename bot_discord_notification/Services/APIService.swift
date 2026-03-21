import Foundation

// Contrato base para cualquier implementación de API.
// Permite cambiar entre un servicio real y uno simulado.
protocol APIServiceProtocol {
    func fetchLatestEvent() async throws -> BotMessage?
    func sendMessage(_ text: String) async throws
}

// Implementación simulada para previews o pruebas locales.
final class MockAPIService: APIServiceProtocol {
    func fetchLatestEvent() async throws -> BotMessage? {
        // Simula una pequeña latencia de red.
        try await Task.sleep(for: .milliseconds(500))

        return BotMessage(
            id: UUID().uuidString,
            type: .doubleCoins,
            title: "Double Coins",
            body: "Double Coins will be hosted in 2 hours in Plasma Survival.",
            source: "mock-bot-receptor",
            createdAt: Date()
        )
    }

    func sendMessage(_ text: String) async throws {
        // Simula el envío sin tocar Discord real.
        try await Task.sleep(for: .milliseconds(300))
        print("Mock send: \(text)")
    }
}

// Implementación real que habla con el helper HTTP desplegado en la VM.
final class LiveAPIService: APIServiceProtocol {
    private let session: URLSession
    private let baseURL: URL
    private let decoder: JSONDecoder

    // Token de ejemplo. Reemplázalo por tu token real antes de usar la app.
    private let apiToken = "REPLACE_WITH_YOUR_API_TOKEN"

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func fetchLatestEvent() async throws -> BotMessage? {
        // Pide el evento más reciente registrado por el helper.
        let url = baseURL.appending(path: "events/latest")
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }

        if data.isEmpty { return nil }
        return try decoder.decode(BotMessage.self, from: data)
    }

    func sendMessage(_ text: String) async throws {
        // Envía un mensaje libre al canal de Discord usando la API del helper.
        let url = baseURL.appending(path: "messages/send")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiToken)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(["text": text])

        let (_, response) = try await session.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }
}
