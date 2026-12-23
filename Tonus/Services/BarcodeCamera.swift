import AVFoundation
import SwiftUI
import UIKit

enum CameraAccess {
    static func request() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: true
        case .notDetermined: await AVCaptureDevice.requestAccess(for: .video)
        default: false
        }
    }

    static var isAvailable: Bool { AVCaptureDevice.default(for: .video) != nil }
}

/// Kamerabild, das EAN-Codes erkennt.
struct BarcodeCamera: UIViewRepresentable {
    let isTorchOn: Bool
    let isPaused: Bool
    let found: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(found: found) }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoLayer.videoGravity = .resizeAspectFill
        view.videoLayer.session = context.coordinator.session
        context.coordinator.start()
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        context.coordinator.found = found
        context.coordinator.update(torch: isTorchOn, paused: isPaused)
    }

    static func dismantleUIView(_ view: PreviewView, coordinator: Coordinator) { coordinator.stop() }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, @unchecked Sendable {
        let session = AVCaptureSession()
        var found: (String) -> Void
        private let queue = DispatchQueue(label: "de.tonus.camera")
        private var device: AVCaptureDevice?
        private var isPaused = false
        private var lastCode: (text: String, count: Int) = ("", 0)

        init(found: @escaping (String) -> Void) { self.found = found }

        func start() {
            queue.async { [self] in
                if session.inputs.isEmpty { configure() }
                session.startRunning()
            }
        }

        func stop() { queue.async { [self] in session.stopRunning() } }

        func update(torch: Bool, paused: Bool) {
            if isPaused, !paused { lastCode = ("", 0) }
            isPaused = paused
            queue.async { [self] in
                guard let device, device.hasTorch, (device.torchMode == .on) != torch, (try? device.lockForConfiguration()) != nil else { return }
                device.torchMode = torch ? .on : .off
                device.unlockForConfiguration()
            }
        }

        private func configure() {
            guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back), let input = try? AVCaptureDeviceInput(device: camera) else { return }
            session.beginConfiguration()
            defer { session.commitConfiguration() }
            session.sessionPreset = .high
            if session.canAddInput(input) { session.addInput(input) }
            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else { return }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: .main)
            let wanted: [AVMetadataObject.ObjectType] = [.ean13, .ean8]
            output.metadataObjectTypes = wanted.filter { output.availableMetadataObjectTypes.contains($0) }
            device = camera
            guard (try? camera.lockForConfiguration()) != nil else { return }
            if camera.isFocusModeSupported(.continuousAutoFocus) { camera.focusMode = .continuousAutoFocus }
            if camera.isAutoFocusRangeRestrictionSupported { camera.autoFocusRangeRestriction = .near }
            // Leicht vergrößert, damit der Code groß genug ist, ohne zu nah heranzugehen (Naheinstellgrenze).
            camera.videoZoomFactor = min(1.8, camera.activeFormat.videoMaxZoomFactor)
            camera.unlockForConfiguration()
        }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard !isPaused, let code = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue else { return }
            // Zweimal hintereinander gelesen: schützt vor vereinzelten Lesefehlern.
            lastCode = lastCode.text == code ? (code, lastCode.count + 1) : (code, 1)
            guard lastCode.count == 2 else { return }
            found(code)
        }
    }
}

/// Systemkamera für ein einzelnes Foto. Das Bild wird nicht in der Mediathek gespeichert.
struct PhotoCamera: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done(info[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
