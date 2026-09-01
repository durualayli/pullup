//
//  ProfileViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/6/26.
//

import Foundation
import UIKit
import Combine

/// The view model for SettingsView
@MainActor
class ProfileViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var user: User?
    @Published var isLoading = false
    @Published var pendingUpdate = false
    @Published var errorMessage: String?
    @Published var selectedImage: UIImage?
    
    // MARK: - Fetch

    func fetchMe() async {
        isLoading = true
        do {
            user = try await NetworkManager.shared.fetchMe()
            NetworkManager.shared.currentUser = user
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    // MARK: - Update activities

    func updateProfileImage() async {
        guard let image = selectedImage,
              let imageData = image.jpegData(compressionQuality: 0.6) else { return }
        isLoading = true
        do {
            let imageUrl = try await NetworkManager.shared.uploadImage(imageData, folder: "profiles")
            user = try await NetworkManager.shared.updateProfile(profileImageUrl: imageUrl, silent: true)
            NetworkManager.shared.currentUser = user
            pendingUpdate = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func updateProfile(name: String, username: String) async {
        isLoading = true
        errorMessage = nil
        do {
            user = try await NetworkManager.shared.updateProfile(name: name, username: username, silent: true)
            NetworkManager.shared.currentUser = user
            pendingUpdate = true
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    func emitProfileUpdate() async {
        guard pendingUpdate, let user = user else { return }
        do {
            _ = try await NetworkManager.shared.updateProfile(
                name: user.name,
                username: user.username,
                profileImageUrl: user.profileImageUrl,
                silent: false
            )
            pendingUpdate = false
        } catch {}
    }
}
