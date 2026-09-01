//
//  CameraManager.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import AVFoundation
import SwiftUI
import Combine

/// The camera manager
class CameraManager: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
    
    // MARK: - Properties
    
    @Published var currentSession: AVCaptureSession
    let backSession = AVCaptureSession()
    let frontSession = AVCaptureSession()
    private var backPhotoOutput = AVCapturePhotoOutput()
    private var frontPhotoOutput = AVCapturePhotoOutput()
    private var currentPosition: AVCaptureDevice.Position = .back
    private var captureCompletion: ((UIImage) -> Void)?
    
    override init() {
           currentSession = backSession
           super.init()
       }
    
    var session: AVCaptureSession { currentPosition == .back ? backSession : frontSession }

    // MARK: - Sessions
    
    func startSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            self.backSession.beginConfiguration()
            self.backSession.sessionPreset = .photo
            self.setupInput(position: .back, session: self.backSession)
            self.backSession.addOutput(self.backPhotoOutput)
            self.backSession.commitConfiguration()
            self.backSession.startRunning()
            self.frontSession.beginConfiguration()
            self.frontSession.sessionPreset = .photo
            self.setupInput(position: .front, session: self.frontSession)
            self.frontSession.addOutput(self.frontPhotoOutput)
            self.frontSession.commitConfiguration()
        }
    }

    func stopSession() {
        DispatchQueue.global(qos: .userInitiated).async {
            self.backSession.stopRunning()
            self.frontSession.stopRunning()
        }
    }
    
    // MARK: - Camera switch

    func switchToFront(completion: (() -> Void)? = nil) {
            DispatchQueue.global(qos: .userInitiated).async {
                self.backSession.stopRunning()
                self.frontSession.startRunning()
                self.currentPosition = .front
                DispatchQueue.main.async {
                    self.currentSession = self.frontSession
                    completion?()
                }
            }
        }

    func switchToBack(completion: (() -> Void)? = nil) {
        DispatchQueue.global(qos: .userInitiated).async {
            self.frontSession.stopRunning()
            self.backSession.startRunning()
            self.currentPosition = .back
            DispatchQueue.main.async {
                self.currentSession = self.backSession
                completion?()
            }
        }
    }

    private func setupInput(position: AVCaptureDevice.Position, session: AVCaptureSession) {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else { return }
        session.addInput(input)
    }
    
    // MARK: - Capture

    func capturePhoto(flashMode: AVCaptureDevice.FlashMode = .off, completion: @escaping (UIImage) -> Void) {
        let output = currentPosition == .back ? backPhotoOutput : frontPhotoOutput
        guard session.isRunning,
              let connection = output.connection(with: .video),
              connection.isEnabled,
              connection.isActive else {
            return
        }
        captureCompletion = completion
        let settings = AVCapturePhotoSettings()
        if output.supportedFlashModes.contains(flashMode) {
            settings.flashMode = flashMode
        }
        output.capturePhoto(with: settings, delegate: self)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else { return }
        DispatchQueue.main.async {
            let finalImage: UIImage
            if self.currentPosition == .front {
                if let cgImage = image.cgImage {
                    finalImage = UIImage(cgImage: cgImage, scale: image.scale, orientation: .leftMirrored)
                } else {
                    finalImage = image
                }
            } else {
                finalImage = image
            }
            self.captureCompletion?(finalImage)
            self.captureCompletion = nil
        }
    }
}
