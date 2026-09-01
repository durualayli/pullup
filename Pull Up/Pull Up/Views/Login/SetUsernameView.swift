//
//  SetUsernameView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/23/26.
//

import SwiftUI

/// The main view for setting up username and name after Apple/Google sign-in
struct SetUsernameView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var loginViewModel: LoginViewModel
    @StateObject private var viewModel = SetUsernameViewModel()
    @State private var showImagePicker = false
    @State private var agreedToTerms = false
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 26) {
                header
                profileImagePicker
                fields
                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(Constants.Fonts.labelNormal)
                        .foregroundStyle(Constants.Colors.white)
                }
                termsAgreement
                submitButton
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView(image: $viewModel.selectedImage, sourceType: .photoLibrary)
        }
        .onAppear {
            if viewModel.name.isEmpty, let pending = loginViewModel.pendingSignInName {
                viewModel.name = pending
            }
        }
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("almost there")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
            Text("edit your name if needed, and choose a username")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.7))
        }
    }
    
    private var profileImagePicker: some View {
        HStack {
            Spacer()
            Button {
                showImagePicker = true
            } label: {
                ZStack {
                    if let selectedImage = viewModel.selectedImage {
                        Image(uiImage: selectedImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 90, height: 90)
                            .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Constants.Colors.white.opacity(0.15))
                            .frame(width: 90, height: 90)
                            .overlay(
                                VStack(spacing: 6) {
                                    Image(systemName: "camera.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(Constants.Colors.white.opacity(0.7))
                                    Text("add photo")
                                        .font(Constants.Fonts.labelLight)
                                        .foregroundStyle(Constants.Colors.white.opacity(0.7))
                                }
                            )
                    }
                    Image(systemName: "pencil.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Constants.Colors.white)
                        .offset(x: 30, y: 30)
                }
            }
            Spacer()
        }
    }
    
    private var fields: some View {
        VStack(spacing: 12) {
            TextField("", text: $viewModel.name, prompt: Text("name")
                .foregroundStyle(Constants.Colors.white.opacity(0.6)))
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .glass()
                .customShadow()
            TextField("", text: $viewModel.username, prompt: Text("username")
                .foregroundStyle(Constants.Colors.white.opacity(0.6)))
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white)
                .autocapitalization(.none)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .glass()
                .customShadow()
                .onChange(of: viewModel.username) { _, new in
                    viewModel.username = String(new.lowercased()
                        .filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
                        .prefix(30))
                }
        }
    }
    
    private var termsAgreement: some View {
        HStack(spacing: 4) {
            Button {
                agreedToTerms.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: agreedToTerms ? "checkmark.square.fill" : "square")
                        .foregroundStyle(Constants.Colors.white.opacity(0.8))
                        .font(.system(size: 16))
                    Text("I agree to the")
                        .foregroundStyle(Constants.Colors.white.opacity(0.6))
                }
                .contentShape(Rectangle())
            }
            Link("Terms of Use", destination: URL(string: "https://www.hellopullup.app/terms")!)
                .tint(Constants.Colors.white)
                .underline()
            Button {
                agreedToTerms.toggle()
            } label: {
                Text("and the")
                    .foregroundStyle(Constants.Colors.white.opacity(0.6))
                    .contentShape(Rectangle())
            }
            Link("Privacy Policy", destination: URL(string: "https://www.hellopullup.app/privacy")!)
                .tint(Constants.Colors.white)
                .underline()
        }
        .font(Constants.Fonts.labelLight)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
    }
    
    private var submitButton: some View {
        Button {
            Task {
                if await viewModel.submit() {
                    loginViewModel.needsUsernameSetup = false
                }
            }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text("continue")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .customShadow()
        .disabled(!viewModel.isValid || !agreedToTerms || viewModel.isLoading)
        .opacity((!viewModel.isValid || !agreedToTerms || viewModel.isLoading) ? 0.6 : 1.0)
    }
}

// MARK: - Previews

#Preview("Set Username") {
    SetUsernameView()
        .environmentObject(LoginViewModel())
}
