import SwiftUI

struct SplashView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image("personalIcon")
                .resizable()
                .scaledToFit()
                .frame(width: 220, height: 220)
                .accessibilityHidden(true)

            Text("Widget Factory")
                .font(.brand(34, relativeTo: .largeTitle))
            Text("by Rony")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    SplashView()
}
