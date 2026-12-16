import SwiftUI

/// Foto da internet pelo ImagePipeline: reduzida ao tamanho da tela e guardada em cache.
/// Se a foto já está na memória, aparece direto (sem piscar ao rolar a lista de volta).
struct RemoteImage<Content: View, Placeholder: View, Failure: View>: View {
    let url: URL
    /// Lado maior em pontos em que a foto aparece.
    let points: CGFloat
    @ViewBuilder var content: (Image) -> Content
    @ViewBuilder var placeholder: () -> Placeholder
    @ViewBuilder var failure: () -> Failure

    @Environment(\.displayScale) private var displayScale
    @State private var loaded: UIImage?
    @State private var failed = false

    private var pixels: Int { Int((points * displayScale).rounded(.up)) }

    var body: some View {
        let image = loaded ?? ImagePipeline.cached(url, pixels: pixels)
        Group {
            if let image {
                content(Image(uiImage: image).resizable())
            } else if failed {
                failure()
            } else {
                placeholder()
            }
        }
        .task(id: "\(url.absoluteString)#\(pixels)") {
            guard ImagePipeline.cached(url, pixels: pixels) == nil else { return }
            failed = false
            let result = await ImagePipeline.shared.image(for: url, pixels: pixels)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                loaded = result
                failed = result == nil
            }
        }
    }
}
