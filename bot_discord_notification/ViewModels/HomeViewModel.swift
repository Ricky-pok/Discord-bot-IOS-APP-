import Foundation

// ViewModel principal de la pantalla inicial.
// Coordina API, notificaciones locales y preferencias del usuario.
@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var preferences: [NotificationPreference] = []
    @Published private(set) var recentMessages: [BotMessage] = []
    @Published private(set) var isLoading = false

    // Textos que alimentan el estado visible en la interfaz.
    @Published var statusMessage = "Connect to Plasma Corp alerts and choose what should ping your phone."
    @Published var composerText = ""
    @Published var authorizationStatus = "Unknown"
    @Published var notificationSupportStatus = "Local notifications while the app is open"
    @Published var pollIntervalDescription = "Auto-refresh every 10 seconds while the app is open"

    private let apiService: APIServiceProtocol
    private let notificationService: NotificationServiceProtocol
    private let preferenceStore: PreferenceStoreProtocol

    // Guarda el último evento ya entregado para evitar duplicados.
    private var lastDeliveredEventID: String?

    // Tarea de polling mientras la app está activa.
    private var pollingTask: Task<Void, Never>?

    init(
        apiService: APIServiceProtocol,
        notificationService: NotificationServiceProtocol,
        preferenceStore: PreferenceStoreProtocol
    ) {
        self.apiService = apiService
        self.notificationService = notificationService
        self.preferenceStore = preferenceStore
        self.preferences = preferenceStore.loadPreferences()
        syncNotificationStatus()
    }

    deinit {
        pollingTask?.cancel()
    }

    func requestNotificationAccess() async {
        // Pide permisos al sistema y actualiza el estado mostrado en pantalla.
        await notificationService.requestAuthorization()
        syncNotificationStatus()
    }

    func refreshNotificationStatus() async {
        // Relee el estado de permisos por si cambió fuera de la app.
        await notificationService.refreshSettings()
        syncNotificationStatus()
    }

    func sendTestNotification() async {
        // Lanza una notificación local manual para pruebas rápidas.
        await notificationService.scheduleTestNotification()
        syncNotificationStatus()
        statusMessage = "Scheduled a local test notification."
    }

    func refreshOnLaunch() async {
        // En el primer arranque intenta traer el último evento disponible.
        guard recentMessages.isEmpty else { return }
        await checkLatestEvent()
    }

    func startPolling() {
        // Evita crear más de una tarea de polling al mismo tiempo.
        guard pollingTask == nil else { return }

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                // Consulta periódica al helper mientras la app está abierta.
                try? await Task.sleep(for: .seconds(10))
                guard !Task.isCancelled else { break }
                await self?.checkLatestEvent(silent: true)
            }
        }
    }

    func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    func isEnabled(for type: AlertType) -> Bool {
        preferences.first(where: { $0.type == type })?.isEnabled ?? false
    }

    func setEnabled(_ isEnabled: Bool, for type: AlertType) {
        // Actualiza y persiste la preferencia de un tipo de alerta.
        guard let index = preferences.firstIndex(where: { $0.type == type }) else { return }
        preferences[index].isEnabled = isEnabled
        preferenceStore.savePreferences(preferences)
    }

    func sendComposerMessage() async {
        let text = composerText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isLoading else { return }

        isLoading = true
        statusMessage = "Sending message to Discord..."

        do {
            try await apiService.sendMessage(text)
            composerText = ""
            statusMessage = "Message sent to the Discord channel."
        } catch {
            statusMessage = "Could not send your message to Discord."
        }

        isLoading = false
    }

    func checkLatestEvent(silent: Bool = false) async {
        // Evita solapar peticiones manuales y automáticas.
        guard !isLoading else { return }
        isLoading = true

        if !silent {
            statusMessage = "Checking Plasma Corp event feed..."
        }

        do {
            guard let message = try await apiService.fetchLatestEvent() else {
                if !silent {
                    statusMessage = "The bot is online, but no event has been reported yet."
                }
                isLoading = false
                return
            }

            // Siempre se refleja el último mensaje recibido en la UI.
            recentMessages = [message]

            // Si ya se notificó este evento, no se repite.
            guard lastDeliveredEventID != message.id else {
                if !silent {
                    statusMessage = "No new alert since your last check."
                }
                isLoading = false
                return
            }

            lastDeliveredEventID = message.id

            if isEnabled(for: message.type) {
                // Si el tipo está habilitado, se agenda la notificación local.
                await notificationService.scheduleNotification(for: message)
                syncNotificationStatus()
                statusMessage = silent
                    ? "Watching for new Plasma Corp alerts. Latest: \(message.title)."
                    : "Plasma Corp alert delivered for \(message.title)."
            } else {
                statusMessage = "\(message.title) came in, but that alert type is turned off."
            }
        } catch {
            if !silent {
                statusMessage = "Could not reach the Plasma Corp bot server."
            }
        }

        isLoading = false
    }

    private func syncNotificationStatus() {
        // Sincroniza los textos visibles con el estado interno del servicio.
        authorizationStatus = notificationService.authorizationStatusDescription
        notificationSupportStatus = notificationService.notificationSupportDescription
    }
}
