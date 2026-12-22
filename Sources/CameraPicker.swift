import SwiftUI
import UIKit

/// Usa la app de Cámara que ya trae el iPhone (UIImagePickerController con
/// showsCameraControls = true): obturador, flash, cambio de lente, todo nativo.
/// Solo le superponemos el botón de estrella para la sugerencia de encuadre con IA.
struct CameraPicker: UIViewControllerRepresentable {
    /// image: la foto tomada. starTriggered: true si se tomó con el botón de estrella.
    var onCapture: (UIImage, Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCapture: onCapture) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.cameraDevice = .rear
        picker.showsCameraControls = true
        picker.allowsEditing = false

        let overlay = StarOverlayView(frame: UIScreen.main.bounds)
        overlay.button.addTarget(context.coordinator, action: #selector(Coordinator.starTapped), for: .touchUpInside)
        picker.cameraOverlayView = overlay
        context.coordinator.picker = picker
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onCapture: (UIImage, Bool) -> Void
        weak var picker: UIImagePickerController?
        private var starTriggered = false

        init(onCapture: @escaping (UIImage, Bool) -> Void) { self.onCapture = onCapture }

        @objc func starTapped() {
            starTriggered = true
            picker?.takePicture()
        }

        func imagePickerController(_ picker: UIImagePickerController,
                                    didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            let flag = starTriggered
            starTriggered = false
            guard let image = info[.originalImage] as? UIImage else { return }
            onCapture(image, flag)
        }
    }
}

/// Vista superpuesta a la cámara nativa: transparente salvo por el botón de estrella,
/// para que el resto de los toques (enfoque, pellizco para zoom) sigan llegando a la cámara del sistema.
final class StarOverlayView: UIView {
    let button = UIButton(type: .custom)
    private let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
    private let icon = UIImageView(image: UIImage(systemName: "sparkles"))

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = true

        let size: CGFloat = 58
        // A la derecha del obturador nativo (centrado), cerca del borde inferior.
        button.frame = CGRect(x: frame.width / 2 + 78 - size / 2, y: frame.height - 46 - size, width: size, height: size)
        button.layer.cornerRadius = 16
        button.layer.borderWidth = 1
        button.layer.borderColor = UIColor(red: 0.96, green: 0.77, blue: 0.09, alpha: 0.6).cgColor
        button.clipsToBounds = true

        blur.frame = button.bounds
        blur.isUserInteractionEnabled = false
        blur.layer.cornerRadius = 16
        blur.clipsToBounds = true
        button.insertSubview(blur, at: 0)

        icon.tintColor = UIColor(red: 0.96, green: 0.77, blue: 0.09, alpha: 1)
        icon.contentMode = .center
        icon.frame = button.bounds
        icon.isUserInteractionEnabled = false
        button.addSubview(icon)

        addSubview(button)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) no implementado") }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let converted = convert(point, to: button)
        return button.bounds.contains(converted) ? button : nil
    }
}
