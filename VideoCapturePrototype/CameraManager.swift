//
//  CameraManager.swift
//  VideoCapturePrototype
//

import AVFoundation
import Combine
import CoreImage
import SwiftUI

@MainActor
class CameraManager: NSObject, ObservableObject {
    private let captureSession = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.videocaptureprototype.session", qos: .userInitiated)
    private nonisolated let ciContext = CIContext()

    @Published var currentFrame: CGImage?
    @Published var isAuthorized = false
    @Published var error: String?

    override init() {
        super.init()
        checkAuthorization()
    }

    private func checkAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            isAuthorized = true
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    self?.isAuthorized = granted
                    if granted {
                        self?.setupSession()
                    } else {
                        self?.error = "Camera access denied"
                    }
                }
            }
        case .denied, .restricted:
            isAuthorized = false
            error = "Camera access denied. Please enable in System Settings."
        @unknown default:
            error = "Unknown camera authorization status"
        }
    }

    private func setupSession() {
        sessionQueue.async { [weak self] in
            self?.configureSession()
        }
    }

    private func configureSession() {
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .hd1280x720

        // Add camera input
        guard let camera = AVCaptureDevice.default(for: .video) else {
            Task { @MainActor in self.error = "No camera found" }
            return
        }

        do {
            let input = try AVCaptureDeviceInput(device: camera)
            guard captureSession.canAddInput(input) else {
                Task { @MainActor in self.error = "Cannot add camera input" }
                return
            }
            captureSession.addInput(input)
        } catch {
            Task { @MainActor in self.error = "Camera input error: \(error.localizedDescription)" }
            return
        }

        // Add video output
        let output = AVCaptureVideoDataOutput()
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: sessionQueue)

        guard captureSession.canAddOutput(output) else {
            Task { @MainActor in self.error = "Cannot add video output" }
            return
        }
        captureSession.addOutput(output)

        captureSession.commitConfiguration()
        captureSession.startRunning()
    }

    func stop() {
        sessionQueue.async { [weak self] in
            self?.captureSession.stopRunning()
        }
    }
}

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput,
                                   didOutput sampleBuffer: CMSampleBuffer,
                                   from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }

        Task { @MainActor [weak self] in
            self?.currentFrame = cgImage
        }
    }
}
