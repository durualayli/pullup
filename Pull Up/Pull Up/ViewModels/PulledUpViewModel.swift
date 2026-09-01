//
//  PulledUpViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/10/26.
//

import Foundation
import Combine

/// The view model for PulledUpView
@MainActor
class PulledUpViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var photos: [PullUpPhoto] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    init() {
        setupSocketListeners()
    }
    
    // MARK: - Sockets

    private func setupSocketListeners() {
        SocketService.shared.onNewPullUpPhoto { [weak self] photoDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: photoDict)
                let photo = try JSONDecoder().decode(PullUpPhoto.self, from: data)
                if !self.photos.contains(where: { $0.id == photo.id }) {
                    self.photos.insert(photo, at: 0)
                }
            } catch {
            }
        }
        
        SocketService.shared.onNewReactionPhoto { [weak self] dict in
            guard let self,
                  let photoId = dict["photoId"] as? Int,
                  let emoji = dict["emoji"] as? String,
                  let userDict = dict["user"] as? [String: Any],
                  let userData = try? JSONSerialization.data(withJSONObject: userDict),
                  let user = try? JSONDecoder().decode(User.self, from: userData),
                  let index = self.photos.firstIndex(where: { $0.id == photoId }) else { return }
            var updatedReactions = self.photos[index].reactions.filter { $0.user?.id != user.id }
            let newReaction = Reaction(
                id: Int(Date().timeIntervalSince1970),
                emoji: emoji,
                user: user,
                createdAt: ISO8601DateFormatter().string(from: Date())
            )
            updatedReactions.append(newReaction)
            self.photos[index] = PullUpPhoto(
                id: self.photos[index].id,
                frontImageUrl: self.photos[index].frontImageUrl,
                backImageUrl: self.photos[index].backImageUrl,
                author: self.photos[index].author,
                post: self.photos[index].post,
                reactions: updatedReactions,
                createdAt: self.photos[index].createdAt
            )
        }

        SocketService.shared.onReactionRemovedPhoto { [weak self] dict in
            guard let self,
                  let photoId = dict["photoId"] as? Int,
                  let userId = dict["userId"] as? Int,
                  let index = self.photos.firstIndex(where: { $0.id == photoId }) else { return }
            let isAccountDeleted = dict["isAccountDeleted"] as? Bool ?? false
            let updatedReactions: [Reaction]
            if isAccountDeleted {
                updatedReactions = self.photos[index].reactions.map { reaction in
                    if reaction.user?.id == userId {
                        return Reaction(id: reaction.id, emoji: reaction.emoji, user: nil, createdAt: reaction.createdAt)
                    }
                    return reaction
                }
            } else {
                updatedReactions = self.photos[index].reactions.filter { $0.user?.id != userId }
            }
            self.photos[index] = PullUpPhoto(
                id: self.photos[index].id,
                frontImageUrl: self.photos[index].frontImageUrl,
                backImageUrl: self.photos[index].backImageUrl,
                author: self.photos[index].author,
                post: isAccountDeleted ? nil : self.photos[index].post,
                reactions: updatedReactions,
                createdAt: self.photos[index].createdAt
            )
        }
        
        SocketService.shared.onAccountDeleted { [weak self] userId in
            guard let self else { return }
            self.photos = self.photos.map { photo in
                if photo.author.id == userId {
                    return PullUpPhoto(
                        id: photo.id,
                        frontImageUrl: photo.frontImageUrl,
                        backImageUrl: photo.backImageUrl,
                        author: photo.author,
                        post: nil,
                        reactions: photo.reactions,
                        createdAt: photo.createdAt
                    )
                }
                return photo
            }
        }
        
        SocketService.shared.onFriendRemoved { [weak self] userId in
            guard let self else { return }
            self.photos.removeAll { $0.author.id == userId }
        }
        
        SocketService.shared.onFriendRequestAccepted { [weak self] _ in
            guard let self else { return }
            Task { await self.fetchPhotos() }
        }
    }
    
    // MARK: - Fetch

    func fetchPhotos() async {
        if photos.isEmpty { isLoading = true }
        do {
            photos = try await NetworkManager.shared.fetchPullUpPhotos()
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func timeAgo(from dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateString) else { return "" }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        if seconds < 86400 { return "\(seconds / 3600)h ago" }
        let dateFormatter = DateFormatter()
        let calendar = Calendar.current
        if calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            dateFormatter.dateFormat = "MMM d"
        } else {
            dateFormatter.dateFormat = "MMM d, yyyy"
        }
        return dateFormatter.string(from: date)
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
        } catch {
            await fetchPhotos()
        }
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
        } catch {
            await fetchPhotos()
        }
    }
}
