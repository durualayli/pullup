//
//  ForgotPasswordView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/27/26.
//

import SwiftUI

/// The main view for forgetting password
struct ForgotPasswordView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var viewModel: LoginViewModel
    @State private var email = ""
    @State private var emailSent = false
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                if emailSent {
                    sent
                } else {
                    contentSection
                    button
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .navigationBarBackButtonHidden(true)
        .navigationDestination(isPresented: $viewModel.showResetPassword) {
            ResetPasswordView()
                .environmentObject(viewModel)
        }
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Constants.Colors.titleColor)
            }
            Text("forgot password")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
        }
    }
    
    private var sent: some View {
        VStack(alignment: .center, spacing: 16) {
            Image(systemName: "envelope.circle.fill")
                .font(.system(size: 64))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Constants.Colors.white)
            VStack(alignment: .center, spacing: 14) {
                Text("check your email 📬")
                    .font(Constants.Fonts.s3)
                    .foregroundStyle(Constants.Colors.white)
                Text("we sent a reset link to \(email). click it and come back to set your new password.")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 40)
    }
    
    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("enter your email and a reset link will be sent")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.8))
            TextField("", text: $email, prompt: Text("email")
                .foregroundStyle(Constants.Colors.white.opacity(0.6)))
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white)
                .autocapitalization(.none)
                .keyboardType(.emailAddress)
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .glass()
                .customShadow()
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white)
            }
        }
    }
    
    private var button: some View {
        Button {
            Task {
                await viewModel.requestPasswordReset(email: email)
                if viewModel.errorMessage == nil {
                    emailSent = true
                }
            }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text("send reset link")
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
    }
}

// MARK: - Previews

#Preview("Forgot Password") {
    NavigationStack {
        ForgotPasswordView()
            .environmentObject(LoginViewModel())
    }
}

#Preview("Email Sent") {
    let vm = LoginViewModel()
    return NavigationStack {
        ForgotPasswordView()
            .environmentObject(vm)
    }
}
