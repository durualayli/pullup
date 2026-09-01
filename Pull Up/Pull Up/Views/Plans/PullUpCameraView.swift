//
//  PullUpCameraView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import SwiftUI
import AVFoundation

/// The main view for posting a pulled up post
struct PullUpCameraView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var camera = CameraManager()
    @StateObject private var viewModel = PullUpCameraViewModel()
    @State private var backImage: UIImage? = nil
    @State private var frontImage: UIImage? = nil
    @State private var capturedBack = false
    @State private var retakesLeft: Int
    @State private var showingFront = false
    @State private var isSwitchingCamera = false
    @State private var frontIsCover = false
    @State private var flashOn = false
    @State private var showScreenFlash = false
    var onRetake: () -> Void
    var onCompleted: (PullUpPhoto) -> Void
    let post: Post
    
    init(post: Post, retakesLeft: Int, onRetake: @escaping () -> Void, onCompleted: @escaping (PullUpPhoto) -> Void) {
        self.post = post
        self.onRetake = onRetake
        self.onCompleted = onCompleted
        self._retakesLeft = State(initialValue: retakesLeft)
        if retakesLeft == 0, let saved = ImageStorage.loadImages(postId: post.id) {
            self._backImage = State(initialValue: saved.back)
            self._frontImage = State(initialValue: saved.front)
            self._capturedBack = State(initialValue: true)
        }
    }
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if !capturedBack {
                backCameraView
            } else if frontImage == nil {
                frontCameraView
            } else {
                previewView
            }
        }
        .onAppear { camera.startSession() }
        .onDisappear { camera.stopSession() }
    }
    
    // MARK: - Supporting
    
    private var retakesLabel: some View {
        Text(retakesLeft == 0 ? "no retakes left" : "\(retakesLeft) retakes left")
            .font(Constants.Fonts.labelNormal)
            .foregroundStyle(Constants.Colors.white.opacity(0.7))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.4))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var retakeButton: some View {
        Button {
            frontImage = nil
            backImage = nil
            capturedBack = false
            retakesLeft -= 1
            onRetake()
            isSwitchingCamera = true
            camera.switchToBack { isSwitchingCamera = false }
        } label: {
            Image(systemName: "arrow.uturn.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Constants.Colors.white)
                .padding(12)
                .background(Color.black.opacity(0.4))
                .clipShape(Circle())
                .contentShape(Circle())
        }
    }
    
    private var backCameraView: some View {
        ZStack {
            CameraPreviewView(session: camera.currentSession)
                .ignoresSafeArea()
            VStack {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Constants.Colors.white)
                            .padding(12)
                            .background(Color.black.opacity(0.4))
                            .clipShape(Circle())
                            .contentShape(Circle())
                    }
                    Spacer()
                    flashButton
                    retakesLabel
                }
                .padding(.horizontal, 18)
                .padding(.top, 60)
                Spacer()
                Text("take a photo from the plan")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.7))
                    .padding(.bottom, 14)
                Button {
                    camera.capturePhoto(flashMode: flashOn ? .on : .off) { image in
                        backImage = image
                        capturedBack = true
                        isSwitchingCamera = true
                        camera.switchToFront { isSwitchingCamera = false }
                    }
                } label: {
                    captureButton
                }
                .padding(.bottom, 60)
            }
        }
    }
    
    private var frontCameraView: some View {
        ZStack {
            CameraPreviewView(session: camera.currentSession)
                .ignoresSafeArea()
            if showScreenFlash {
                Color.white.ignoresSafeArea()
            }
            if isSwitchingCamera {
                Color.black.ignoresSafeArea()
                ProgressView().tint(Constants.Colors.white).scaleEffect(1.5)
            }
            VStack {
                HStack {
                    if retakesLeft > 0 { retakeButton }
                    Spacer()
                    flashButton
                    retakesLabel
                }
                .padding(.horizontal, 18)
                .padding(.top, 60)
                Spacer()
                Text("now take a selfie")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.7))
                    .padding(.bottom, 14)
                Button {
                    captureFrontWithFlashIfNeeded()
                } label: {
                    captureButton
                }
                .disabled(isSwitchingCamera)
                .padding(.bottom, 60)
            }
        }
    }
    
    private var previewView: some View {
        ZStack {
            ZStack(alignment: .topTrailing) {
                if let image = showingFront ? frontImage : backImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .ignoresSafeArea()
                }
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        frontIsCover.toggle()
                        showingFront = frontIsCover
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "camera.rotate")
                            .font(.system(size: 14, weight: .semibold))
                        Text(frontIsCover ? "selfie as cover" : "plan as cover")
                            .font(Constants.Fonts.labelNormal)
                    }
                    .foregroundStyle(Constants.Colors.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.4))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(20)
            }
            VStack {
                HStack {
                    if retakesLeft > 0 { retakeButton }
                    Spacer()
                    retakesLabel
                }
                .padding(.horizontal, 18)
                .padding(.top, 60)
                Spacer()
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(Constants.Fonts.labelNormal)
                        .foregroundStyle(.red)
                        .padding(.bottom, 8)
                }
                Button {
                    Task {
                        guard let back = backImage, let front = frontImage else { return }
                        if let photo = await viewModel.uploadAndPost(
                            post: post,
                            backImage: back,
                            frontImage: front,
                            frontIsCover: frontIsCover
                        ) {
                            onCompleted(photo)
                            dismiss()
                        }
                    }
                } label: {
                    if viewModel.isUploading {
                        ProgressView().tint(Constants.Colors.coral)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    } else {
                        Text("pulled up 📸")
                            .font(Constants.Fonts.labelBold)
                            .foregroundStyle(Constants.Colors.coral)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                }
                .background(Constants.Colors.white)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .contentShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 18)
                .padding(.bottom, 60)
            }
        }
    }
    
    private var captureButton: some View {
        Circle()
            .fill(Constants.Colors.white)
            .frame(width: 72, height: 72)
            .overlay(
                Circle()
                    .stroke(Constants.Colors.white.opacity(0.3), lineWidth: 4)
                    .frame(width: 82, height: 82)
            )
    }
    
    private var flashButton: some View {
        Button {
            flashOn.toggle()
        } label: {
            Image(systemName: flashOn ? "bolt.fill" : "bolt.slash.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(flashOn ? .yellow : Constants.Colors.white)
                .padding(12)
                .background(Color.black.opacity(0.4))
                .clipShape(Circle())
                .contentShape(Circle())
        }
    }
    
    private func captureFrontWithFlashIfNeeded() {
        guard flashOn else {
            camera.capturePhoto(flashMode: .off) { image in
                frontImage = image
                if let back = backImage {
                    ImageStorage.saveImages(back: back, front: image, postId: post.id)
                }
            }
            return
        }
        withAnimation(.easeIn(duration: 0.1)) { showScreenFlash = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            camera.capturePhoto(flashMode: .off) { image in
                frontImage = image
                if let back = backImage {
                    ImageStorage.saveImages(back: back, front: image, postId: post.id)
                }
                withAnimation(.easeOut(duration: 0.2)) { showScreenFlash = false }
            }
        }
    }
}
