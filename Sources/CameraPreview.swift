import AVFoundation
import AVKit
import SwiftUI

/// Affiche le flux de la caméra en plein écran.
/// Sur iOS 17.2 et plus, les boutons de volume (et les télécommandes Bluetooth « déclencheur selfie »,
/// qui se font passer pour un bouton de volume) appellent `onShutter`.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    var onShutter: (() -> Void)?

    final class Coordinator {
        var onShutter: (() -> Void)?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill

        context.coordinator.onShutter = onShutter
        if #available(iOS 17.2, *) {
            let coordinator = context.coordinator
            let interaction = AVCaptureEventInteraction { event in
                if event.phase == .ended {
                    coordinator.onShutter?()
                }
            }
            view.addInteraction(interaction)
        }
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        context.coordinator.onShutter = onShutter
        uiView.fixOrientation()
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        var previewLayer: AVCaptureVideoPreviewLayer {
            // swiftlint:disable:next force_cast
            layer as! AVCaptureVideoPreviewLayer
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            fixOrientation()
        }

        func fixOrientation() {
            if let connection = previewLayer.connection {
                CameraManager.setPortrait(connection)
            }
        }
    }
}
