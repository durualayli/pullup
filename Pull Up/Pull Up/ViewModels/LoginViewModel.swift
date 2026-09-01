//
//  LoginViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation
import Combine
import UIKit
import GoogleSignIn
import AuthenticationServices

/// The view model for LoginView
@MainActor
class LoginViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var isLoggedIn: Bool = false
    @Published var isLoading: Bool = false
    @Published var errorMessage: String? = nil
    @Published var signupSuccess = false
    @Published var showResetPassword = false
    @Published var resetPasswordError: String?
    @Published var needsUsernameSetup = false
    @Published var pendingSignInName: String? = nil
    @Published var userCount: Int? = nil
    private var pollTask: Task<Void, Never>? = nil
    private let pendingImageKey = "pendingProfileImagePath"
    var pendingResetToken: String? = nil

    init() {
        self.isLoggedIn = NetworkManager.shared.isLoggedIn()
        setupSocketListeners()
        if isLoggedIn {
            Task { await checkNeedsUsernameSetup() }
        }
    }
    
    // MARK: - Sockets
    
    func setupSocketListeners() {
        SocketService.shared.onAccountDeletedSelf { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                await NetworkManager.shared.logout()
                self.isLoggedIn = false
            }
        }
    }
    
    // MARK: - Signup
    
    func signup(email: String, username: String, name: String, password: String, profileImageUrl: String? = nil) async {
        isLoading = true
        errorMessage = nil
        do {
            try await NetworkManager.shared.signup(
                email: email,
                username: username,
                name: name,
                password: password,
                profileImageUrl: profileImageUrl
            )
            signupSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func savePendingImage(_ image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.6) else { return }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent("pending_profile.jpg")
        try? data.write(to: path)
        UserDefaults.standard.set(path.path, forKey: pendingImageKey)
    }

    func loadPendingImage() -> UIImage? {
        guard let path = UserDefaults.standard.string(forKey: pendingImageKey) else { return nil }
        return UIImage(contentsOfFile: path)
    }

    func clearPendingImage() {
        guard let path = UserDefaults.standard.string(forKey: pendingImageKey) else { return }
        try? FileManager.default.removeItem(atPath: path)
        UserDefaults.standard.removeObject(forKey: pendingImageKey)
    }
    
    func checkNeedsUsernameSetup() async {
        do {
            let user = try await NetworkManager.shared.fetchMe()
            if user.username == nil {
                await NetworkManager.shared.logout()
                await MainActor.run { isLoggedIn = false }
            } else {
                NetworkManager.shared.currentUser = user
            }
        } catch {
            await NetworkManager.shared.logout()
            await MainActor.run { isLoggedIn = false }
        }
    }
    
    // MARK: - Login
    
    func login(email: String, password: String) async {
        isLoading = true
        errorMessage = nil
        do {
            _ = try await NetworkManager.shared.login(email: email, password: password)
            if let image = loadPendingImage(),
               let imageData = image.jpegData(compressionQuality: 0.6) {
                let imageUrl = try? await NetworkManager.shared.uploadImage(imageData, folder: "profiles")
                if let imageUrl {
                    _ = try? await NetworkManager.shared.updateProfile(profileImageUrl: imageUrl, silent: true)
                    NetworkManager.shared.currentUser?.profileImageUrl = imageUrl
                }
                clearPendingImage()
            }
            if let token = UserDefaults.standard.string(forKey: "deviceToken") {
                Task { try? await NetworkManager.shared.saveDeviceToken(token) }
            }
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func googleSignIn(idToken: String, name: String? = nil) async {
        isLoading = true
        errorMessage = nil
        if let name, !name.isEmpty {
            pendingSignInName = name
        }
        do {
            let needsUsername = try await NetworkManager.shared.googleSignIn(idToken: idToken)
            needsUsernameSetup = needsUsername
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func appleSignIn(identityToken: String, name: String?) async {
        isLoading = true
        errorMessage = nil
        if let name, !name.isEmpty {
                pendingSignInName = name
                UserDefaults.standard.set(name, forKey: "appleSignInName")
        } else if let savedName = UserDefaults.standard.string(forKey: "appleSignInName") {
            pendingSignInName = savedName
        }
        do {
            let needsUsername = try await NetworkManager.shared.appleSignIn(identityToken: identityToken, name: name)
            needsUsernameSetup = needsUsername
            isLoggedIn = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func signInWithGoogle(presenting rootVC: UIViewController) {
        GIDSignIn.sharedInstance.signIn(withPresenting: rootVC) { [weak self] result, error in
            guard let self, let result, error == nil else { return }
            guard let idToken = result.user.idToken?.tokenString else { return }
            let name = result.user.profile?.name
            Task {
                await self.googleSignIn(idToken: idToken, name: name)
            }
        }
    }
    
    func handleAppleSignIn(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let identityToken = String(data: tokenData, encoding: .utf8) else { return }
            let fullName = credential.fullName
            let name = [fullName?.givenName, fullName?.familyName]
                .compactMap { $0 }
                .joined(separator: " ")
            Task {
                await appleSignIn(identityToken: identityToken, name: name.isEmpty ? nil : name)
            }
        case .failure:
            break
        }
    }
    
    func logout() {
        Task {
            await NetworkManager.shared.logout()
            await MainActor.run { self.isLoggedIn = false }
        }
    }
    
    func requestPasswordReset(email: String) async {
        isLoading = true
        errorMessage = nil
        do {
            let token = try await NetworkManager.shared.forgotPassword(email: email)
            if !token.isEmpty {
                pendingResetToken = token
                pollTask = Task { await pollResetToken() }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func pollResetToken() async {
        guard let token = pendingResetToken else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            let verified = (try? await NetworkManager.shared.checkResetToken(token: token)) ?? false
            if verified {
                await MainActor.run { showResetPassword = true }
                break
            }
        }
    }

    func resetPassword(newPassword: String) async {
        guard let token = pendingResetToken else { return }
        isLoading = true
        resetPasswordError = nil
        do {
            try await NetworkManager.shared.resetPassword(token: token, newPassword: newPassword)
            pendingResetToken = nil
            pollTask?.cancel()
            showResetPassword = false
        } catch {
            resetPasswordError = error.localizedDescription
        }
        isLoading = false
    }
    
    // MARK: - Account deletion
    
    func deleteAccount() async {
        do {
            try await NetworkManager.shared.deleteAccount()
            logout()
        } catch {
            await MainActor.run {
                isLoggedIn = false
            }
        }
    }
    
    // MARK: - User count
    
    func fetchUserCount() async {
        userCount = try? await NetworkManager.shared.fetchUserCount()
    }
}
