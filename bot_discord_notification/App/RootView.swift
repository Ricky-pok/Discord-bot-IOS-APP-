import SwiftUI

// Vista raíz de la aplicación.
// Su única responsabilidad es montar la navegación y el fondo visual.
struct RootView: View {
    @StateObject private var viewModel: HomeViewModel

    init(viewModel: HomeViewModel) {
        // StateObject garantiza que el ViewModel viva mientras viva esta vista raíz.
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // Fondo general de la app.
                LinearGradient(
                    colors: [AppColors.background, AppColors.backgroundGlow, AppColors.backgroundGlowSecondary],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                HomeView(viewModel: viewModel)
            }
        }
        .tint(AppColors.accent)
    }
}

#Preview {
    NavigationStack {
        ZStack {
            LinearGradient(
                colors: [AppColors.background, AppColors.backgroundGlow, AppColors.backgroundGlowSecondary],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            // Vista previa usando servicios simulados para no depender del servidor real.
            HomeView(
                viewModel: HomeViewModel(
                    apiService: MockAPIService(),
                    notificationService: LocalNotificationService(),
                    preferenceStore: UserDefaultsPreferenceStore()
                )
            )
        }
    }
}
