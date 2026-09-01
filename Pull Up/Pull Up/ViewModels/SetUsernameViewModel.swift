//
//  SetUsernameViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/23/26.
//

import Foundation
import Combine
import UIKit

/// The view model for SetUsernameView
@MainActor
class SetUsernameViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var username = ""
    @Published var name = ""
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedImage: UIImage? = nil
    
    // MARK: - Activities
    
    var isValid: Bool {
        !username.isEmpty && !name.isEmpty
    }
    
    func submit() async -> Bool {
        isLoading = true
        errorMessage = nil
        do {
            var profileImageUrl: String? = nil
            if let selectedImage, let imageData = selectedImage.jpegData(compressionQuality: 0.6) {
                profileImageUrl = try await NetworkManager.shared.uploadImage(imageData, folder: "profiles")
            }
            _ = try await NetworkManager.shared.setUsername(username: username, name: name, profileImageUrl: profileImageUrl)
            isLoading = false
            return true
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
            return false
        }
    }
}
