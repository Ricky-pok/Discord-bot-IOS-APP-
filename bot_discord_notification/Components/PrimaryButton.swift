import SwiftUI

struct PrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppTypography.bodyEmphasis)
                .foregroundStyle(AppColors.primaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.small)
        }
        .buttonStyle(.borderedProminent)
        .tint(AppColors.accentSecondary)
    }
}

#Preview {
    PrimaryButton(title: "Continue") {}
        .padding()
}
