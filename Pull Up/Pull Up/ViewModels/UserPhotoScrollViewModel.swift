//
//  UserPhotoScrollViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 7/24/26.
//

import Foundation
import Combine

/// The view model for UserPhotosScrollView
@MainActor
class UserPhotoScrollViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var photos: [PullUpPhoto]
    
    init(photos: [PullUpPhoto]) {
        self.photos = photos
    }
    
    // MARK: - Reaction activities
    
    func addReaction(photoId: Int, emoji: String) async {
        guard let index = photos.firstIndex(where: { $0.id == photoId }) else { return }
        let currentUserId = NetworkManager.shared.currentUser?.id
        var updatedReactions = photos[index].reactions.filter { $0.user?.id != currentUserId }
        if let currentUser = NetworkManager.shared.currentUser {
            let newReaction = Reaction(
                id: Int(Date().timeIntervalSince1970),
                emoji: emoji,
                user: currentUser,
                createdAt: ISO8601DateFormatter().string(from: Date())
            )
            updatedReactions.append(newReaction)
        }
        photos[index] = PullUpPhoto(
            id: photos[index].id, frontImageUrl: photos[index].frontImageUrl,
            backImageUrl: photos[index].backImageUrl, author: photos[index].author,
            post: photos[index].post, reactions: updatedReactions,
            createdAt: photos[index].createdAt
        )
        do {
            try await NetworkManager.shared.addReactionToPhoto(photoId: photoId, emoji: emoji)
        } catch {}
    }

    func removeReaction(photoId: Int) async {
        guard let index = photos.firstIndex(where: { $0.id == photoId }) else { return }
        let currentUserId = NetworkManager.shared.currentUser?.id
        photos[index] = PullUpPhoto(
            id: photos[index].id, frontImageUrl: photos[index].frontImageUrl,
            backImageUrl: photos[index].backImageUrl, author: photos[index].author,
            post: photos[index].post,
            reactions: photos[index].reactions.filter { $0.user?.id != currentUserId },
            createdAt: photos[index].createdAt
        )
        do {
            try await NetworkManager.shared.removeReactionFromPhoto(photoId: photoId)
        } catch {}
    }
}
