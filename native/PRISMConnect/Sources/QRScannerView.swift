import AVFoundation
import SwiftUI

struct QRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let onFailure: (String) -> Void

    func makeUIViewController(context: Context) -> QRScannerController {
        let controller = QRScannerController()
        controller.onCode = onCode
        controller.onFailure = onFailure
        return controller
    }

    func updateUIViewController(_ controller: QRScannerController, context: Context) {
        controller.onCode = onCode
        controller.onFailure = onFailure
    }

    static func dismantleUIViewController(_ controller: QRScannerController, coordinator: ()) {
        controller.stopScanning()
    }
}

final class QRScannerController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCode: ((String) -> Void)?
    var onFailure: ((String) -> Void)?

    private let captureSession = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "ie.donegaletb.prism.connect.qr-camera")
    private lazy var previewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
    private var didScan = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.cornerRadius = 14
        previewLayer.masksToBounds = true
        view.layer.addSublayer(previewLayer)
        configureCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer.frame = view.bounds
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        stopScanning()
    }

    func stopScanning() {
        sessionQueue.async { [captureSession] in
            if captureSession.isRunning { captureSession.stopRunning() }
        }
    }

    private func configureCamera() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            guard let camera = AVCaptureDevice.default(for: .video) else {
                DispatchQueue.main.async { self.onFailure?("No camera is available on this device.") }
                return
            }

            do {
                let input = try AVCaptureDeviceInput(device: camera)
                self.captureSession.beginConfiguration()

                guard self.captureSession.canAddInput(input) else {
                    self.captureSession.commitConfiguration()
                    DispatchQueue.main.async { self.onFailure?("The camera could not be opened.") }
                    return
                }
                self.captureSession.addInput(input)

                let output = AVCaptureMetadataOutput()
                guard self.captureSession.canAddOutput(output) else {
                    self.captureSession.commitConfiguration()
                    DispatchQueue.main.async { self.onFailure?("QR scanning is not available on this device.") }
                    return
                }
                self.captureSession.addOutput(output)
                output.setMetadataObjectsDelegate(self, queue: .main)
                guard output.availableMetadataObjectTypes.contains(.qr) else {
                    self.captureSession.commitConfiguration()
                    DispatchQueue.main.async { self.onFailure?("QR scanning is not available on this device.") }
                    return
                }
                output.metadataObjectTypes = [.qr]
                self.captureSession.commitConfiguration()
                self.captureSession.startRunning()
            } catch {
                DispatchQueue.main.async { self.onFailure?("Unable to start the camera. Check camera access in Settings.") }
            }
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !didScan,
              let code = metadataObjects
                .compactMap({ $0 as? AVMetadataMachineReadableCodeObject })
                .first(where: { $0.type == .qr })?.stringValue else { return }
        didScan = true
        stopScanning()
        onCode?(code)
    }
}
