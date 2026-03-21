import Foundation
import UserNotifications

// Contrato para el manejo de notificaciones dentro de la app.
// En esta versión se usan notificaciones locales, no push remotas.
@MainActor
protocol NotificationServiceProtocol: AnyObject {
    var authorizationStatusDescription: String { get }
    var notificationSupportDescription: String { get }
    func requestAuthorization() async
    func scheduleNotification(for message: BotMessage) async
    func scheduleTestNotification() async
    func refreshSettings() async
}

// Servicio concreto que pide permisos y agenda notificaciones locales.
@MainActor
final class LocalNotificationService: NSObject, NotificationServiceProtocol, UNUserNotificationCenterDelegate {
    private let center = UNUserNotificationCenter.current()

    // Estado amigable para mostrar en la UI.
    private(set) var authorizationStatusDescription = "Unknown"
    private(set) var notificationSupportDescription = "Local notifications while the app is open"

    override init() {
        super.init()
        // La propia clase actúa como delegate para controlar la presentación.
        center.delegate = self
    }

    func requestAuthorization() async {
        do {
            // Solicita permisos de alerta, sonido y badge.
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            authorizationStatusDescription = granted ? "Granted" : "Denied"
        } catch {
            authorizationStatusDescription = "Authorization error: \(error.localizedDescription)"
        }

        await refreshSettings()
    }

    func scheduleNotification(for message: BotMessage) async {
        // Convierte un mensaje del bot en una notificación local.
        await scheduleNotification(
            id: message.id,
            title: message.title,
            body: message.body
        )
    }

    func scheduleTestNotification() async {
        // Notificación manual para verificar que el permiso y la UI funcionen.
        await scheduleNotification(
            id: "test_\(Int(Date().timeIntervalSince1970))",
            title: "Test Notification",
            body: "Local notifications are working while the app is open."
        )
    }

    func refreshSettings() async {
        // Lee el estado actual del permiso directamente desde el sistema.
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            authorizationStatusDescription = "Granted"
        case .denied:
            authorizationStatusDescription = "Denied"
        case .notDetermined:
            authorizationStatusDescription = "Not requested"
        @unknown default:
            authorizationStatusDescription = "Unknown"
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // Permite mostrar banner/sonido incluso cuando la app está abierta.
        [.banner, .sound, .badge, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        // Guarda una descripción simple de la última notificación abierta.
        notificationSupportDescription = "Last opened notification: \(response.notification.request.identifier)"
    }

    private func scheduleNotification(id: String, title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        // Se usa un retraso corto para que la notificación aparezca casi de inmediato.
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

        do {
            try await center.add(request)
            notificationSupportDescription = "Local notification scheduled"
        } catch {
            notificationSupportDescription = "Notification failed: \(error.localizedDescription)"
        }
    }
}
