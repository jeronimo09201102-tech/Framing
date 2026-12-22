import SwiftUI

@main
struct FramingApp: App {
    var body: some Scene { WindowGroup { RootView() } }
}

// MARK: - Paleta: negro, amarillo y un café cálido. Minimalista.
extension Color {
    static let fBlack = Color(red: 0.04, green: 0.035, blue: 0.03)
    static let fPanel = Color(red: 0.09, green: 0.08, blue: 0.075)
    static let fAmber = Color(red: 0.96, green: 0.77, blue: 0.09)
    static let fCoffee = Color(red: 0.47, green: 0.33, blue: 0.22)
    static let fCoffeeLight = Color(red: 0.70, green: 0.55, blue: 0.40)
    static let fInk = Color(red: 0.93, green: 0.92, blue: 0.90)
    static let fInkDim = Color(red: 0.93, green: 0.92, blue: 0.90).opacity(0.55)
}

/// Panel traslúcido "liquid glass": rectangular, con material difuminado y borde sutil.
struct GlassPanel<Content: View>: View {
    var tint: Color = .fAmber
    var corner: CGFloat = 20
    @ViewBuilder var content: Content
    var body: some View {
        content
            .background {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .stroke(tint.opacity(0.4), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
            }
    }
}

struct GlassButtonStyle: ButtonStyle {
    var tint: Color = .fAmber
    var corner: CGFloat = 16
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .stroke(tint.opacity(0.45), lineWidth: 1)
                    )
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

struct RootView: View {
    @State private var finalImage: UIImage?
    @State private var aiJustApplied = false
    @State private var analyzing = false

    var body: some View {
        ZStack {
            CameraPicker { image, starTriggered in
                guard starTriggered else {
                    finalImage = image
                    return
                }
                analyzing = true
                DispatchQueue.global(qos: .userInitiated).async {
                    let framed = FramingSuggester.bestFramedImage(from: image)
                    DispatchQueue.main.async {
                        analyzing = false
                        aiJustApplied = true
                        finalImage = framed
                    }
                }
            }
            .ignoresSafeArea()

            if analyzing {
                GlassPanel(tint: .fAmber, corner: 18) {
                    HStack(spacing: 10) {
                        ProgressView().tint(.fAmber)
                        Text("Analizando el mejor encuadre…")
                            .font(.system(.subheadline, design: .rounded)).fontWeight(.semibold)
                            .foregroundStyle(.fInk)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 12)
                }
            }

            if let image = finalImage {
                FilterView(original: image, aiFramed: aiJustApplied) {
                    finalImage = nil
                    aiJustApplied = false
                }
                .transition(.move(edge: .bottom))
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: finalImage != nil)
        .animation(.easeInOut(duration: 0.2), value: analyzing)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
    }
}
