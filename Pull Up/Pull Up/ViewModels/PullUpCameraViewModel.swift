//
//  PullUpCameraViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/18/26.
//

import Foundation
import Combine
import UIKit

/// The view model for PullUpCameraView
@MainActor
class PullUpCameraViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var isUploading = false
    @Published var errorMessage: String?
    
    // MARK: - Upload activities
    
    func uploadAndPost(post: Post, backImage: UIImage, frontImage: UIImage, frontIsCover: Bool) async -> PullUpPhoto? {
        isUploading = true
        do {
            guard let backData = (frontIsCover ? frontImage : backImage).jpegData(compressionQuality: 0.6),
                  let frontData = (frontIsCover ? backImage : frontImage).jpegData(compressionQuality: 0.6) else {
                isUploading = false
                return nil
            }
            async let backUrl = NetworkManager.shared.uploadImage(backData, folder: "pullup")
            async let frontUrl = NetworkManager.shared.uploadImage(frontData, folder: "pullup")
            let (back, front) = try await (backUrl, frontUrl)
            let photo = try await NetworkManager.shared.createPullUpPhoto(
                postId: post.id,
                frontImageUrl: front,
                backImageUrl: back
            )
            ImageStorage.clearImages(postId: post.id)
            UserDefaults.standard.removeObject(forKey: "retakes_\(post.id)")
            isUploading = false
            return photo
        } catch {
            errorMessage = error.localizedDescription
            isUploading = false
            return nil
        }
    }
}
