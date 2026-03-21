import SwiftUI

// Punto de entrada principal de la app iOS.
// Aquí se crean las dependencias compartidas que se inyectan a la vista raíz.
@main
struct BotDiscordNotificationApp: App {
    // Servicio real para hablar con la API HTTP del bot.
    private let apiService: LiveAPIService

    // Almacena las preferencias locales del usuario.
    private let preferenceStore = UserDefaultsPreferenceStore()

    // Servicio encargado de permisos y notificaciones locales.
    private let notificationService: LocalNotificationService

    init() {
        // URL de ejemplo. Cámbiala por la de tu helper antes de compilar.
        self.apiService = LiveAPIService(baseURL: URL(string: "http://YOUR_SERVER_IP:3100")!)
        self.notificationService = LocalNotificationService()
    }

    var body: some Scene {
        WindowGroup {
            // Se arma el ViewModel principal con sus dependencias.
            RootView(
                viewModel: HomeViewModel(
                    apiService: apiService,
                    notificationService: notificationService,
                    preferenceStore: preferenceStore
                )
            )
        }
    }
}
