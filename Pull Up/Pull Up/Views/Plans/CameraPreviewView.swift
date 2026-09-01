//
//  CameraPreviewView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI
import AVFoundation

/// The main view for the camera preview for the pulled up post
struct CameraPreviewView: UIViewRepresentable {
    
    // MARK: - Properties
    
    let session: AVCaptureSession

    // MARK: - UIViewRepresentable
    
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }

    class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
