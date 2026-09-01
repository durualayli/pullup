//
//  ChangePasswordView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/27/26.
//

import SwiftUI

/// The main view for changing password
struct ChangePasswordView: View {
    
    // MARK: - Properties
    
    @Environment(\.dismiss) private var dismiss
    @StateObject private var viewModel = ChangePasswordViewModel()
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    
    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                if viewModel.success {
                    successState
                } else {
                    feedContent
                    button
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .navigationBarBackButtonHidden(true)
    }
    
    // MARK: - Supporting
    
    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Constants.Colors.titleColor)
            }
            Text("change password")
                .font(Constants.Fonts.s2)
                .foregroundStyle(Constants.Colors.titleColor)
        }
    }
    
    private var successState: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Constants.Colors.white)
                .frame(maxWidth: .infinity)
            Text("password changed")
                .font(Constants.Fonts.s3)
                .foregroundStyle(Constants.Colors.white)
        }
        .padding(.top, 40)
    }
    
    private var feedContent: some View {
        VStack(spacing: 12) {
            passwordField(placeholder: "current password", text: $currentPassword)
                passwordField(placeholder: "new password", text: $newPassword)
                passwordField(placeholder: "confirm new password", text: $confirmPassword)
            Text("min 8 characters, one uppercase, lowercase, number and special character")
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
                .padding(.horizontal, 4)
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white)
            }
        }
    }
    
    private func passwordField(placeholder: String, text: Binding<String>) -> some View {
        SecureField("", text: text, prompt: Text(placeholder)
            .foregroundStyle(Constants.Colors.white.opacity(0.5)))
            .font(Constants.Fonts.labelNormal)
            .foregroundStyle(Constants.Colors.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .glass()
            .customShadow()
    }
    
    private var button: some View {
        Button {
            Task {
                await viewModel.changePassword(
                    current: currentPassword,
                    new: newPassword,
                    confirm: confirmPassword
                )
            }
        } label: {
            if viewModel.isLoading {
                ProgressView().tint(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            } else {
                Text("change password")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
        }
        .background(Constants.Colors.titleColor)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .customShadow()
        .contentShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Previews

#Preview("Change Password") {
    NavigationStack {
        ChangePasswordView()
    }
}
