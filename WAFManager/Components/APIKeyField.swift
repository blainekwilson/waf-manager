import SwiftUI

struct APIKeyField: View {
    let title: String

    @Binding var apiKey: String
    @State private var isVisible = false

    var body: some View {
        HStack {
            Group {
                if isVisible {
                    TextField(title, text: $apiKey)
                } else {
                    SecureField(title, text: $apiKey)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .privacySensitive()

            Button {
                isVisible.toggle()
            } label: {
                Image(
                    systemName: isVisible
                        ? "eye.slash"
                        : "eye"
                )
                .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(
                isVisible
                    ? "Hide API Key"
                    : "Show API Key"
            )
        }
        .onDisappear {
            isVisible = false
        }
    }
}
