import SwiftUI

extension View {
    func cardStyle() -> some View {
        self
            .padding(AppSpacing.medium)
            .background(AppColors.surface.opacity(0.94))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(AppColors.accent.opacity(0.26), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: AppColors.accent.opacity(0.18), radius: 14, x: 0, y: 8)
    }
}
