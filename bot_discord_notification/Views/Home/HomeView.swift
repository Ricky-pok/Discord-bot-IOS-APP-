import SwiftUI

// Pantalla principal de la app.
// Muestra estado del sistema, preferencias, envío manual y últimos eventos.
struct HomeView: View {
    @StateObject private var viewModel: HomeViewModel
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: HomeViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.large) {
                heroSection
                notificationsSection
                preferencesSection
                composerSection
                checkSection
                recentMessagesSection
            }
            .padding(AppSpacing.medium)
        }
        .refreshable {
            // Permite hacer pull-to-refresh para consultar el último evento.
            await viewModel.checkLatestEvent()
        }
        .background(AppColors.background)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .toolbarBackground(AppColors.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Plasma Corp Alerts")
                    .font(AppTypography.bodyEmphasis)
                    .foregroundStyle(AppColors.primaryText)
            }
        }
        .task {
            // Secuencia inicial: permisos, estado, primer sync y polling.
            await viewModel.requestNotificationAccess()
            await viewModel.refreshNotificationStatus()
            await viewModel.refreshOnLaunch()
            viewModel.startPolling()
        }
        .onChange(of: scenePhase) { _, newPhase in
            // El polling solo corre cuando la app está activa.
            switch newPhase {
            case .active:
                viewModel.startPolling()
                Task {
                    await viewModel.refreshNotificationStatus()
                    await viewModel.checkLatestEvent(silent: true)
                }
            case .inactive, .background:
                viewModel.stopPolling()
            @unknown default:
                break
            }
        }
    }

    // Cabecera visual principal con branding y resumen del comportamiento actual.
    private var heroSection: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [AppColors.surfaceElevated, AppColors.backgroundGlowSecondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(alignment: .trailing) {
                    ZStack {
                        Circle()
                            .fill(AppColors.accentSecondary.opacity(0.16))
                            .frame(width: 150, height: 150)
                        Circle()
                            .stroke(AppColors.accent.opacity(0.45), lineWidth: 10)
                            .frame(width: 112, height: 112)
                        Circle()
                            .stroke(AppColors.accentSecondary.opacity(0.8), lineWidth: 5)
                            .frame(width: 82, height: 82)
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [AppColors.accent, AppColors.accentSecondary, .clear],
                                    center: .center,
                                    startRadius: 6,
                                    endRadius: 56
                                )
                            )
                            .frame(width: 60, height: 60)
                    }
                    .padding(.trailing, 10)
                }

            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                Text("PLASMA CORP")
                    .font(.caption.weight(.bold))
                    .kerning(2.4)
                    .foregroundStyle(AppColors.accent)

                Text("Portal alerts for Graal Era")
                    .font(AppTypography.title)
                    .foregroundStyle(AppColors.primaryText)

                Text("Sync when you want, auto-refresh while the app is open, and show local alerts on your phone without Apple push setup.")
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.secondaryText)
                    .frame(maxWidth: 260, alignment: .leading)

                HStack(spacing: AppSpacing.small) {
                    statusChip(title: "BOT ONLINE", color: AppColors.success)
                    statusChip(title: "LOCAL ALERTS", color: AppColors.accent)
                }
            }
            .padding(.trailing, 92)
            .padding(AppSpacing.medium)
        }
    }

    // Tarjeta con estado de permisos y prueba manual de notificación.
    private var notificationsSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Notifications")
                .font(AppTypography.heading)
                .foregroundStyle(AppColors.primaryText)

            Text("Permission: \(viewModel.authorizationStatus)")
                .font(AppTypography.body)
                .foregroundStyle(AppColors.secondaryText)

            Text("Status: \(viewModel.notificationSupportStatus)")
                .font(AppTypography.body)
                .foregroundStyle(AppColors.secondaryText)

            Text(viewModel.pollIntervalDescription)
                .font(AppTypography.caption)
                .foregroundStyle(AppColors.accent)

            PrimaryButton(title: "Send Local Test Notification") {
                Task {
                    await viewModel.requestNotificationAccess()
                    await viewModel.sendTestNotification()
                }
            }
            .disabled(viewModel.isLoading)
        }
        .cardStyle()
    }

    // Preferencias del usuario para elegir qué tipos de alerta disparan notificaciones.
    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Alert Types")
                .font(AppTypography.heading)
                .foregroundStyle(AppColors.primaryText)

            ForEach(AlertType.allCases) { type in
                Toggle(isOn: binding(for: type)) {
                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text(type.title)
                            .font(AppTypography.bodyEmphasis)
                            .foregroundStyle(AppColors.primaryText)
                        Text(type.subtitle)
                            .font(AppTypography.caption)
                            .foregroundStyle(AppColors.secondaryText)
                    }
                }
                .toggleStyle(.switch)
                .tint(AppColors.accent)
                .padding(.vertical, AppSpacing.xSmall)
            }
        }
        .cardStyle()
    }

    // Composer para enviar mensajes manuales al canal de Discord.
    private var composerSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Send To Discord")
                .font(AppTypography.heading)
                .foregroundStyle(AppColors.primaryText)

            Text("Type something here and the bot will post it in the Discord channel.")
                .font(AppTypography.body)
                .foregroundStyle(AppColors.secondaryText)

            TextField("Say something...", text: $viewModel.composerText, axis: .vertical)
                .textFieldStyle(.plain)
                .foregroundStyle(AppColors.primaryText)
                .padding(14)
                .background(AppColors.background.opacity(0.65))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(AppColors.accent.opacity(0.35), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            PrimaryButton(
                title: viewModel.isLoading ? "Sending..." : "Send Message"
            ) {
                Task { await viewModel.sendComposerMessage() }
            }
            .disabled(viewModel.isLoading || viewModel.composerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .cardStyle()
    }

    // Tarjeta para forzar una sincronización manual contra el helper.
    private var checkSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Sync With Bot")
                .font(AppTypography.heading)
                .foregroundStyle(AppColors.primaryText)

            Text(viewModel.statusMessage)
                .font(AppTypography.body)
                .foregroundStyle(AppColors.secondaryText)

            PrimaryButton(
                title: viewModel.isLoading ? "Syncing..." : "Check Latest Event"
            ) {
                Task { await viewModel.checkLatestEvent() }
            }
            .disabled(viewModel.isLoading)
        }
        .cardStyle()
    }

    // Lista simple con el último mensaje o evento recibido.
    private var recentMessagesSection: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("Latest Intel")
                .font(AppTypography.heading)
                .foregroundStyle(AppColors.primaryText)

            if viewModel.recentMessages.isEmpty {
                Text("No live event has been pulled in yet.")
                    .font(AppTypography.body)
                    .foregroundStyle(AppColors.secondaryText)
            } else {
                ForEach(viewModel.recentMessages) { message in
                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text(message.title)
                            .font(AppTypography.bodyEmphasis)
                            .foregroundStyle(AppColors.primaryText)
                        Text(message.body)
                            .font(AppTypography.caption)
                            .foregroundStyle(AppColors.secondaryText)
                        Text(message.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(AppColors.accent)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, AppSpacing.xSmall)
                }
            }
        }
        .cardStyle()
    }

    // Chip reutilizable para pequeños estados visuales en la cabecera.
    private func statusChip(title: String, color: Color) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.12))
            .overlay(
                Capsule()
                    .stroke(color.opacity(0.45), lineWidth: 1)
            )
            .clipShape(Capsule())
    }

    // Crea un Binding hacia una preferencia concreta del usuario.
    private func binding(for type: AlertType) -> Binding<Bool> {
        Binding(
            get: { viewModel.isEnabled(for: type) },
            set: { viewModel.setEnabled($0, for: type) }
        )
    }
}

#Preview {
    NavigationStack {
        HomeView(
            viewModel: HomeViewModel(
                apiService: MockAPIService(),
                notificationService: LocalNotificationService(),
                preferenceStore: UserDefaultsPreferenceStore()
            )
        )
    }
}
