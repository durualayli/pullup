//
//  LoginView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import SwiftUI
import _AuthenticationServices_SwiftUI

/// The main view for the login or sign up page
struct LoginView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var viewModel: LoginViewModel
    @State private var selectedImage: UIImage? = nil
    @State private var showImagePicker = false
    @State private var showForgotPassword = false
    @State private var agreedToTerms = false
    @State private var isSignup: Bool
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var name = ""
    
    init(startWithSignup: Bool = false) {
        _isSignup = State(initialValue: startWithSignup)
    }
    
    // MARK: - UI

    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if viewModel.signupSuccess {
                        success
                    } else {
                        header
                        if isSignup { profileImagePicker }
                        fields
                        if let error = viewModel.errorMessage {
                            errorText(error) }
                        if isSignup { termsText }
                        submitButton
                        orDivider
                        signInButtons
                        toggleButton
                        if !isSignup { forgotPasswordButton }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
            }
        }
        .task {
            await viewModel.fetchUserCount()
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView(image: $selectedImage, sourceType: .photoLibrary)
        }
        .navigationDestination(isPresented: $showForgotPassword) {
            ForgotPasswordView()
                .environmentObject(viewModel)
        }
    }
    
    // MARK: - Supporting

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isSignup ? "sign up?" : "pull up?")
                .font(Constants.Fonts.s1)
                .foregroundStyle(Constants.Colors.titleColor)
            if let count = viewModel.userCount, count > 0 {
                Text("\(count)+ people are already pulling up")
                    .font(Constants.Fonts.labelMedium)
                    .foregroundStyle(Constants.Colors.grayPale)
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .leading)))
            }
        }
        .animation(.easeOut(duration: 0.7), value: viewModel.userCount)
    }

    private var profileImagePicker: some View {
        HStack {
            Spacer()
            Button {
                showImagePicker = true
            } label: {
                ZStack {
                    if let selectedImage {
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
            if isSignup {
                inputField(placeholder: "name", text: $name)
                inputField(placeholder: "username", text: $username)
                    .onChange(of: username) { _, new in
                        username = new.lowercased()
                            .filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
                        if username.count > 30 {
                            username = String(username.prefix(30))
                        }
                    }
            }
            inputField(placeholder: "email", text: $email)
                .autocapitalization(.none)
                .keyboardType(.emailAddress)
            inputField(placeholder: "password", text: $password, isSecure: true)
        }
    }

    private func errorText(_ error: String) -> some View {
        Text(error)
            .font(Constants.Fonts.labelNormal)
            .foregroundStyle(Constants.Colors.white)
    }

    private var submitButton: some View {
        Button {
            Task {
                if isSignup {
                    if let selectedImage {
                        viewModel.savePendingImage(selectedImage)
                    }
                    await viewModel.signup(
                        email: email,
                        username: username,
                        name: name,
                        password: password,
                        profileImageUrl: nil
                    )
                } else {
                    await viewModel.login(email: email, password: password)
                }
            }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text(isSignup ? "sign up" : "log in")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .customShadow()
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .disabled(isSignup ? !isSignupValid : (email.isEmpty || password.isEmpty))
        .opacity((isSignup ? !isSignupValid : (email.isEmpty || password.isEmpty)) ? 0.9 : 1.0)
    }
    
    private var googleSignInButton: some View {
        Button {
            if let rootVC = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first?.windows.first?.rootViewController {
                viewModel.signInWithGoogle(presenting: rootVC)
            }
        } label: {
            Image("googlesign")
                .resizable()
                    .scaledToFit()
                    .frame(height: 40)
                    .customShadow()
        }
    }

    private var appleSignInButton: some View {
        SignInWithAppleButton(.signIn) { request in
            request.requestedScopes = [.fullName, .email]
        } onCompletion: { result in
            viewModel.handleAppleSignIn(result)
        }
        .signInWithAppleButtonStyle(.white)
        .frame(height: 37)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .customShadow()
    }
    
    private var termsText: some View {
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

    private var toggleButton: some View {
        Button {
            isSignup.toggle()
            selectedImage = nil
            viewModel.errorMessage = nil
        } label: {
            Text(isSignup ? "already have an account? log in" : "don't have an account? sign up")
                .font(Constants.Fonts.labelBold)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .contentShape(Rectangle())
        }
        .frame(maxWidth: .infinity)
    }

    private var forgotPasswordButton: some View {
        Button {
            showForgotPassword = true
        } label: {
            Text("forgot password?")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .contentShape(Rectangle())
        }
        .frame(maxWidth: .infinity)
    }
    
    private var signInButtons: some View {
        HStack (spacing: 16) {
            appleSignInButton
            googleSignInButton
        }
    }
    
    private var success: some View {
        VStack(alignment: .center, spacing: 16) {
            Image(systemName: "envelope.circle.fill")
                .font(.system(size: 64))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Constants.Colors.white)
            VStack(alignment: .center, spacing: 14) {
                Text("check your email 📬")
                    .font(Constants.Fonts.s3)
                    .foregroundStyle(Constants.Colors.white)
                Text("we sent a verification link to \(email). click it to activate your account.")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
            Button {
                viewModel.signupSuccess = false
                isSignup = false
            } label: {
                Text("back to log in")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Constants.Colors.titleColor)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .customShadow()
            }
        }
        .padding(.top, 40)
    }
    
    private var orDivider: some View {
        HStack {
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Constants.Colors.white.opacity(0.4))
            
            Text("or")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Constants.Colors.white.opacity(0.7))
            
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Constants.Colors.white.opacity(0.4))
        }
    }

    private func inputField(placeholder: String, text: Binding<String>, isSecure: Bool = false) -> some View {
        Group {
            if isSecure {
                SecureField("", text: text, prompt: Text(placeholder)
                    .foregroundStyle(Constants.Colors.white.opacity(0.6)))
            } else {
                TextField("", text: text, prompt: Text(placeholder)
                    .foregroundStyle(Constants.Colors.white.opacity(0.6)))
            }
        }
        .font(Constants.Fonts.labelNormal)
        .foregroundStyle(Constants.Colors.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glass()
        .customShadow()
    }
    
    private var isSignupValid: Bool {
        !name.isEmpty && !username.isEmpty && !email.isEmpty &&
        !password.isEmpty && agreedToTerms
    }
}

// MARK: - Previews

#Preview("Login") {
    LoginView()
        .environmentObject(LoginViewModel())
}

#Preview("Signup") {
    LoginView(startWithSignup: true)
        .environmentObject(LoginViewModel())
}

#Preview("Signup Success") {
    let vm = LoginViewModel()
    vm.signupSuccess = true
    return LoginView()
        .environmentObject(vm)
}
