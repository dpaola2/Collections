//
//  ISBNScannerView.swift
//  Collections
//
//  Created by Dave Paola on 1/17/26.
//

import SwiftUI
import AVFoundation
import Vision

struct ISBNScannerView: View {
    @Binding var scannedISBN: String?
    @Binding var isPresented: Bool
    @State private var hasCameraPermission = false
    @State private var showPermissionDenied = false

    var body: some View {
        ZStack {
            if hasCameraPermission {
                CameraPreviewView(scannedISBN: $scannedISBN, isPresented: $isPresented)
                    .ignoresSafeArea()

                VStack {
                    Spacer()

                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.white, lineWidth: 3)
                        .frame(width: 280, height: 100)
                        .background(Color.clear)

                    Text("Align barcode within frame")
                        .foregroundColor(.white)
                        .padding(.top, 16)
                        .shadow(radius: 2)

                    Spacer()

                    Button("Cancel") {
                        isPresented = false
                    }
                    .foregroundColor(.white)
                    .padding()
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(10)
                    .padding(.bottom, 40)
                }
            } else if showPermissionDenied {
                VStack(spacing: 20) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.secondary)

                    Text("Camera Access Required")
                        .font(.title2)
                        .fontWeight(.semibold)

                    Text("Please enable camera access in Settings to scan ISBN barcodes.")
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal)

                    Button("Open Settings") {
                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(settingsURL)
                        }
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Cancel") {
                        isPresented = false
                    }
                    .foregroundColor(.secondary)
                }
                .padding()
            } else {
                ProgressView("Requesting camera access...")
            }
        }
        .onAppear {
            checkCameraPermission()
        }
    }

    private func checkCameraPermission() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            hasCameraPermission = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        hasCameraPermission = true
                    } else {
                        showPermissionDenied = true
                    }
                }
            }
        case .denied, .restricted:
            showPermissionDenied = true
        @unknown default:
            showPermissionDenied = true
        }
    }
}

struct CameraPreviewView: UIViewControllerRepresentable {
    @Binding var scannedISBN: String?
    @Binding var isPresented: Bool

    func makeUIViewController(context: Context) -> CameraViewController {
        let controller = CameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: CameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(scannedISBN: $scannedISBN, isPresented: $isPresented)
    }

    class Coordinator: NSObject, CameraViewControllerDelegate {
        @Binding var scannedISBN: String?
        @Binding var isPresented: Bool

        init(scannedISBN: Binding<String?>, isPresented: Binding<Bool>) {
            _scannedISBN = scannedISBN
            _isPresented = isPresented
        }

        func didDetectISBN(_ isbn: String) {
            DispatchQueue.main.async {
                self.scannedISBN = isbn
                self.isPresented = false
            }
        }
    }
}

protocol CameraViewControllerDelegate: AnyObject {
    func didDetectISBN(_ isbn: String)
}

class CameraViewController: UIViewController {
    weak var delegate: CameraViewControllerDelegate?

    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasDetectedBarcode = false

    override func viewDidLoad() {
        super.viewDidLoad()
        setupCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        captureSession?.stopRunning()
    }

    private func setupCamera() {
        let session = AVCaptureSession()
        session.sessionPreset = .high

        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return
        }

        if session.canAddInput(input) {
            session.addInput(input)
        }

        let output = AVCaptureVideoDataOutput()
        output.setSampleBufferDelegate(self, queue: DispatchQueue(label: "barcode.scanning.queue"))

        if session.canAddOutput(output) {
            session.addOutput(output)
        }

        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.frame = view.bounds
        view.layer.addSublayer(previewLayer)

        self.previewLayer = previewLayer
        self.captureSession = session

        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }
}

extension CameraViewController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !hasDetectedBarcode,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }

        let request = VNDetectBarcodesRequest { [weak self] request, error in
            guard error == nil,
                  let results = request.results as? [VNBarcodeObservation] else {
                return
            }

            for barcode in results {
                if let payload = barcode.payloadStringValue,
                   self?.isValidISBN(payload) == true {
                    self?.hasDetectedBarcode = true
                    DispatchQueue.main.async {
                        self?.delegate?.didDetectISBN(payload)
                    }
                    return
                }
            }
        }

        request.symbologies = [.ean13, .ean8]

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? handler.perform([request])
    }

    private func isValidISBN(_ code: String) -> Bool {
        let digits = code.filter { $0.isNumber }

        if digits.count == 13 && digits.hasPrefix("978") || digits.hasPrefix("979") {
            return validateISBN13(digits)
        }

        if digits.count == 10 {
            return validateISBN10(code)
        }

        return false
    }

    private func validateISBN13(_ isbn: String) -> Bool {
        let digits = isbn.compactMap { $0.wholeNumberValue }
        guard digits.count == 13 else { return false }

        var sum = 0
        for (index, digit) in digits.enumerated() {
            sum += (index % 2 == 0) ? digit : digit * 3
        }

        return sum % 10 == 0
    }

    private func validateISBN10(_ isbn: String) -> Bool {
        let chars = Array(isbn)
        guard chars.count == 10 else { return false }

        var sum = 0
        for (index, char) in chars.enumerated() {
            let multiplier = 10 - index
            if let digit = char.wholeNumberValue {
                sum += digit * multiplier
            } else if char == "X" && index == 9 {
                sum += 10
            } else {
                return false
            }
        }

        return sum % 11 == 0
    }
}

#Preview {
    ISBNScannerView(scannedISBN: .constant(nil), isPresented: .constant(true))
}
