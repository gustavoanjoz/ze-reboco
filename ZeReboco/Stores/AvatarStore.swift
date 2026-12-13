import SwiftUI
import UIKit
import Observation

/// Foto do perfil: recortada em quadrado e reduzida para 512 px (uns 40 KB), guardada neste iPhone
/// (Application Support/avatar.jpg) e, com sessão na API, também na nuvem (PUT /v1/me/avatar).
@Observable
@MainActor
final class AvatarStore {
    private(set) var image: UIImage?

    private static var fileURL: URL {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "avatar.jpg")
    }

    init(persists: Bool = true) {
        if persists, let data = try? Data(contentsOf: Self.fileURL) { image = UIImage(data: data) }
    }

    /// Guarda a foto escolhida (qualquer tamanho/orientação). Devolve o JPEG para enviar à nuvem.
    @discardableResult
    func set(_ original: UIImage) -> Data? {
        let square = Self.squareCrop(original, side: 512)
        image = square
        let data = square.jpegData(compressionQuality: 0.8)
        if let data { try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtection]) }
        return data
    }

    /// Foto que veio da nuvem (já recortada).
    func setDownloaded(_ data: Data) {
        guard let downloaded = UIImage(data: data) else { return }
        image = downloaded
        try? data.write(to: Self.fileURL, options: [.atomic, .completeFileProtection])
    }

    /// JPEG atual, para enviar à nuvem quando a pessoa entra.
    var jpegData: Data? { image?.jpegData(compressionQuality: 0.8) }

    func remove() {
        image = nil
        try? FileManager.default.removeItem(at: Self.fileURL)
    }

    /// Recorte central em quadrado, já na orientação certa.
    private static func squareCrop(_ image: UIImage, side: CGFloat) -> UIImage {
        let size = image.size
        let scale = side / min(size.width, size.height)
        let drawSize = CGSize(width: size.width * scale, height: size.height * scale)
        let origin = CGPoint(x: (side - drawSize.width) / 2, y: (side - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}

/// Foto do usuário em círculo; sem foto, ícone de usuário.
struct UserAvatar: View {
    @Environment(AvatarStore.self) private var avatar
    var size: CGFloat = 44
    /// Fundo do círculo sem foto (na Início é branco translúcido sobre o laranja).
    var placeholderFill: AnyShapeStyle = AnyShapeStyle(Color.surface)

    var body: some View {
        Group {
            if let image = avatar.image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Circle().fill(placeholderFill)
                    .overlay { PhIcon("person.fill", size: size * 0.45) }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Câmera do iPhone (UIImagePickerController), para "Tirar foto".
struct CameraPicker: UIViewControllerRepresentable {
    /// Câmera da frente e recorte quadrado (foto de perfil). A busca por foto usa a traseira, sem recorte.
    var selfie = true
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraDevice = selfie ? .front : .rear
        picker.allowsEditing = selfie
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = (info[.editedImage] ?? info[.originalImage]) as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
