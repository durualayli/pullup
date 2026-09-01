//
//  CreatePostViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation
import Combine
import UIKit

/// The view model for CreatePostView
@MainActor
class CreatePostViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var groups: [GroupModel] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var selectedImage: UIImage?

    // MARK: - Fetch
    
    func fetchGroups() async {
        do {
            groups = try await NetworkManager.shared.fetchGroups()
        } catch {
            groups = []
        }
    }
    
    // MARK: - Activities
    
    func createPost(title: String, time: String, groupId: Int? = nil) async -> Bool {
        guard !title.isEmpty, !time.isEmpty else {
            errorMessage = "please fill in all fields"
            return false
        }
        guard selectedImage != nil else {
            errorMessage = "please add a photo"
            return false
        }
        isLoading = true
        do {
            var imageUrl: String? = nil
            if let image = selectedImage,
               let imageData = image.jpegData(compressionQuality: 0.6) {
                imageUrl = try await NetworkManager.shared.uploadImage(imageData, folder: "posts")
            }
            _ = try await NetworkManager.shared.createPost(title: title, time: time, groupId: groupId, imageUrl: imageUrl)
            isLoading = false
            return true
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
            return false
        }
    }
}
