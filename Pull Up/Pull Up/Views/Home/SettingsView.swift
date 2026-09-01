//
//  SettingsView.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/13/26.
//

import SwiftUI
import Kingfisher

/// The main view for the settings
struct SettingsView: View {
    
    // MARK: - Properties
    
    @AppStorage("appearanceMode") private var appearanceMode: String = "system"
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var loginViewModel: LoginViewModel
    @StateObject private var viewModel = ProfileViewModel()
    @State private var showImagePicker = false
    @State private var showDeleteAccountAlert = false
    @State private var name = ""
    @State private var username = ""

    // MARK: - UI
    
    var body: some View {
        ZStack {
            Constants.Colors.coral.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 24) {
                header
                profileImage
                userInfo
                Spacer()
                accountButtons
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
        .task {
            await viewModel.fetchMe()
            name = viewModel.user?.name ?? ""
            username = viewModel.user?.username ?? ""
        }
        .onChange(of: viewModel.selectedImage) { _, _ in
            Task { await viewModel.updateProfileImage() }
        }
        .onDisappear {
            Task { await viewModel.emitProfileUpdate() }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePickerView(image: $viewModel.selectedImage, sourceType: .photoLibrary)
        }
        .navigationBarBackButtonHidden(true)
    }
    
    // MARK: - Supporting

    private var header: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(Constants.Colors.titleColor)
                    .font(.system(size: 18, weight: .semibold))
            }
            Text("profile")
                .font(Constants.Fonts.s1)
                .foregroundStyle(Constants.Colors.titleColor)
            Spacer()
            NavigationLink {
                BlockedUsersView()
            } label: {
                HStack {
                    Text("blocked")
                        .font(Constants.Fonts.labelSemibold)
                        .foregroundStyle(Constants.Colors.white.opacity(0.8))
                    Image(systemName: "person.crop.circle.badge.xmark")
                        .font(.system(size: 18))
                        .foregroundStyle(Constants.Colors.white
                            .opacity(0.8))
                }
            }
        }
    }

    private var profileImage: some View {
        HStack {
            Spacer()
            Button {
                showImagePicker = true
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    if let urlString = viewModel.user?.profileImageUrl,
                       let url = URL(string: urlString) {
                        KFImage(url)
                            .placeholder {
                                Circle().fill(Constants.Colors.white.opacity(0.2))
                            }
                            .resizable()
                            .scaledToFill()
                        .frame(width: 100, height: 100)
                        .clipShape(Circle())
                    } else {
                        Circle()
                            .fill(Constants.Colors.white.opacity(0.2))
                            .frame(width: 100, height: 100)
                            .overlay(
                                Image(systemName: "person.crop.circle.fill")
                                    .foregroundStyle(Constants.Colors.white.opacity(0.4))
                                    .font(.system(size: 100))
                            )
                    }
                    Circle()
                        .fill(Constants.Colors.white)
                        .frame(width: 28, height: 28)
                        .overlay(
                            Image(systemName: "camera.fill")
                                .foregroundStyle(Constants.Colors.coral)
                                .font(.system(size: 12))
                        )
                        .customShadow()
                }
            }
            Spacer()
        }
    }

    private var userInfo: some View {
        VStack(spacing: 12) {
            editableField(label: "name", value: $name) {
                Task {
                    let previous = viewModel.user?.name ?? ""
                    await viewModel.updateProfile(name: name, username: username)
                    if viewModel.errorMessage != nil {
                        name = previous
                    }
                }
            }
            editableField(label: "username", value: $username) {
                Task {
                    let previous = viewModel.user?.username ?? ""
                    await viewModel.updateProfile(name: name, username: username)
                    if viewModel.errorMessage != nil {
                        username = previous
                    } else {
                        username = viewModel.user?.username ?? username
                    }
                }
            }
            .onChange(of: username) { _, new in
                username = String(new.lowercased()
                    .filter { $0.isLetter || $0.isNumber || $0 == "." || $0 == "_" }
                    .prefix(30))
            }
            HStack {
                Text("email")
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.6))
                Spacer()
                Text(displayEmail)
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .glass()
            .customShadow()
            NavigationLink {
                ChangePasswordView()
            } label: {
                Text("change password")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .glass()
                    .customShadow()
                    .contentShape(RoundedRectangle(cornerRadius: 16))
            }
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(Constants.Fonts.labelNormal)
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                    .padding(.horizontal, 4)
            }
            appearanceToggle
        }
    }

    private func editableField(label: String, value: Binding<String>, onSubmit: @escaping () -> Void) -> some View {
        HStack {
            Text(label)
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white.opacity(0.6))
            Spacer()
            TextField("", text: value, prompt: Text(label)
                .foregroundStyle(Constants.Colors.white.opacity(0.4)))
                .font(Constants.Fonts.labelNormal)
                .foregroundStyle(Constants.Colors.white)
                .multilineTextAlignment(.trailing)
                .onSubmit(onSubmit)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .glass()
        .customShadow()
    }

    private var accountButtons: some View {
        VStack(spacing: 12) {
            Button {
                loginViewModel.logout()
            } label: {
                Text("log out")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.coral)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Constants.Colors.titleColor)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .customShadow()
            }
            Button {
                showDeleteAccountAlert = true
            } label: {
                Text("delete account")
                    .font(Constants.Fonts.labelBold)
                    .foregroundStyle(Constants.Colors.white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .glass()
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .customShadow()
            }
            .alert("delete account?", isPresented: $showDeleteAccountAlert) {
                Button("delete", role: .destructive) {
                    Task { await loginViewModel.deleteAccount() }
                }
                Button("cancel", role: .cancel) {}
            } message: {
                Text("this will permanently delete your account, posts and all your data. this can't be undone.")
            }
            HStack(spacing: 4) {
                Link("Terms of Use", destination: URL(string: "https://www.hellopullup.app/terms")!)
                    .tint(Constants.Colors.white)
                    .underline()
                Text("|")
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                Link("Privacy Policy", destination: URL(string: "https://www.hellopullup.app/privacy")!)
                    .tint(Constants.Colors.white)
                    .underline()
                Text("|")
                    .foregroundStyle(Constants.Colors.white.opacity(0.8))
                Link("Support", destination: URL(string: "https://www.hellopullup.app/support")!)
                    .tint(Constants.Colors.white)
                    .underline()
            }
            .font(Constants.Fonts.labelLight)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
        }
        .padding(.bottom, 24)
    }
    
    private var appearanceToggle: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("appearance", selection: $appearanceMode) {
                Text("system").tag("system")
                Text("light").tag("light")
                Text("dark").tag("dark")
            }
            .pickerStyle(.segmented)
        }
    }
    
    private var displayEmail: String {
        guard let email = viewModel.user?.email else { return "" }
        if email.hasSuffix("@privaterelay.appleid.com") {
            return "with Apple"
        }
        return email
    }
}

// MARK: - Previews

#Preview {
    SettingsView()
        .environmentObject(LoginViewModel())
}
