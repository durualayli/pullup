//
//  UserProfileViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/11/26.
//

import Foundation
import Combine

/// The view model for UserProfileView
@MainActor
class UserProfileViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var photos: [PullUpPhoto] = []
    @Published var personalStreak: Int = 0
    @Published var isLoading = false
    @Published var isFriend = false
    let user: User

    init(user: User) {
        self.user = user
        setupSocketListeners()
    }
    
    // MARK: - Sockets

    private func setupSocketListeners() {
        SocketService.shared.onNewPullUpPhoto { [weak self] photoDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: photoDict)
                let photo = try JSONDecoder().decode(PullUpPhoto.self, from: data)
                if photo.author.id == self.user.id && !self.photos.contains(where: { $0.id == photo.id }) {
                    self.photos.insert(photo, at: 0)
                }
            } catch {
            }
        }
    }
    
    // MARK: - Fetch

    func fetchPhotos() async {
        isLoading = true
        do {
            let photosResult = try await NetworkManager.shared.fetchUserPullUpPhotos(userId: user.id)
            photos = photosResult.photos
            isFriend = photosResult.isFriend
            
            let streakResult = try await NetworkManager.shared.fetchFriendPersonalStreak(userId: user.id)
            personalStreak = streakResult.streak
        } catch {
        }
        isLoading = false
    }
}
