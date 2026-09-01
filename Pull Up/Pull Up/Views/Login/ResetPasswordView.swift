//
//  ResetPasswordView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/27/26.
//

import SwiftUI

/// The main view for resetting password
struct ResetPasswordView: View {
    
    // MARK: - Properties
    
    @EnvironmentObject private var viewModel: LoginViewModel
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                fields
                if let error = viewModel.resetPasswordError {
                    errorText(error)
                }
                button
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .navigationBarBackButtonHidden(true)
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        Text("set new password")
            .font(Constants.Fonts.s2)
            .foregroundStyle(Constants.Colors.titleColor)
    }
    
    private var fields: some View {
        VStack(spacing: 12) {
            passwordField(placeholder: "new password", text: $newPassword)
            passwordField(placeholder: "confirm new password", text: $confirmPassword)
            Text("min 8 characters, one uppercase, lowercase, number and special character")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .padding(.horizontal, 4)
        }
    }
    
    private func passwordField(placeholder: String, text: Binding<String>) -> some View {
        SecureField("", text: text, prompt: Text(placeholder)
            .foregroundStyle(Constants.Colors.white.opacity(0.6)))
        .font(Constants.Fonts.labelNormal)
        .foregroundStyle(Constants.Colors.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .glass()
        .customShadow()
    }
    
    private func errorText(_ error: String) -> some View {
        Text(error)
            .font(Constants.Fonts.labelNormal)
            .foregroundStyle(Constants.Colors.white)
    }
    
    private var button: some View {
        Button {
            guard newPassword == confirmPassword else {
                viewModel.resetPasswordError = "passwords don't match"
                return
            }
            Task { await viewModel.resetPassword(newPassword: newPassword) }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            } else {
                Text("set password")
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

#Preview {
    NavigationStack {
        ResetPasswordView()
            .environmentObject(LoginViewModel())
    }
}
