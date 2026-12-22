import SwiftUI
import Photos

struct FilterView: View {
    let original: UIImage
    var aiFramed: Bool = false
    let onDone: () -> Void

    @State private var selected: FilterKind = .original
    @State private var recommended: [FilterKind] = []
    @State private var thumbs: [FilterKind: UIImage] = [:]
    @State private var preview: UIImage?
    @State private var saving = false
    @State private var saved = false
    @State private var saveError = false
    @State private var showAIBanner = false

    private let thumbBase: UIImage

    init(original: UIImage, aiFramed: Bool = false, onDone: @escaping () -> Void) {
        self.original = original
        self.aiFramed = aiFramed
        self.onDone = onDone
        let targetWidth: CGFloat = 220
        let scale = targetWidth / original.size.width
        let size = CGSize(width: targetWidth, height: original.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        self.thumbBase = renderer.image { _ in original.draw(in: CGRect(origin: .zero, size: size)) }
    }

    private var others: [FilterKind] { FilterKind.allCases.filter { !recommended.contains($0) } }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                Image(uiImage: preview ?? original)
                    .resizable().scaledToFit()
                    .background(Color.black)

                Button(action: onDone) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.fInk)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(GlassButtonStyle(tint: .fInkDim, corner: 12))
                .padding(16)

                if showAIBanner {
                    GlassPanel(tint: .fAmber, corner: 14) {
                        Text("✨ Encuadre aplicado")
                            .font(.system(.footnote, design: .rounded)).fontWeight(.semibold)
                            .foregroundStyle(.fAmber)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                    }
                    .padding(.top, 16)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .transition(.opacity)
                }
            }
            .frame(maxHeight: .infinity)

            GlassPanel(tint: .fCoffeeLight, corner: 28) {
                VStack(alignment: .leading, spacing: 16) {
                    if !recommended.isEmpty {
                        sectionTitle("✨ Para esta foto")
                        filterRow(recommended)
                    }
                    sectionTitle("Filtros")
                    filterRow([.original] + others)

                    Button {
                        save()
                    } label: {
                        HStack {
                            if saving { ProgressView().tint(.fBlack) }
                            Text(saved ? "Guardada ✓" : "Guardar en galería")
                        }
                        .font(.system(.body, design: .rounded)).fontWeight(.bold)
                        .foregroundStyle(.fBlack)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.fAmber))
                    }
                    .disabled(saving || saved)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    if saveError {
                        Text("No se pudo guardar. Permite el acceso a Fotos en Ajustes.")
                            .font(.caption).foregroundStyle(.fInkDim)
                            .padding(.horizontal, 16)
                    }
                }
                .padding(.vertical, 16)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .background(Color.fBlack)
        .task {
            await prepare()
            if aiFramed {
                withAnimation { showAIBanner = true }
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                withAnimation { showAIBanner = false }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded)).fontWeight(.bold)
            .foregroundStyle(.fInk)
            .padding(.horizontal, 16)
    }

    private func filterRow(_ kinds: [FilterKind]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(kinds) { kind in
                    Button { apply(kind) } label: {
                        VStack(spacing: 6) {
                            Image(uiImage: thumbs[kind] ?? thumbBase)
                                .resizable().scaledToFill()
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(selected == kind ? Color.fAmber : Color.fCoffee.opacity(0.4),
                                                lineWidth: selected == kind ? 2.5 : 1)
                                )
                            Text(kind.name)
                                .font(.system(.caption2, design: .rounded))
                                .foregroundStyle(selected == kind ? .fAmber : .fInkDim)
                                .lineLimit(1)
                        }
                        .frame(width: 72)
                    }
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func prepare() async {
        recommended = FilterEngine.recommended(for: original)
        for kind in FilterKind.allCases {
            thumbs[kind] = FilterEngine.thumbnail(kind, base: thumbBase)
        }
    }

    private func apply(_ kind: FilterKind) {
        selected = kind
        preview = kind == .original ? original : FilterEngine.render(kind, on: original)
    }

    private func save() {
        saving = true
        saveError = false
        let finalImage = preview ?? original
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { saving = false; saveError = true }
                return
            }
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from: finalImage)
            } completionHandler: { ok, _ in
                DispatchQueue.main.async {
                    saving = false
                    if ok {
                        saved = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { onDone() }
                    } else {
                        saveError = true
                    }
                }
            }
        }
    }
}
