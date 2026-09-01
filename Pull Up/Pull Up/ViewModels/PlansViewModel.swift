//
//  PlansViewModel.swift
//  Pull Up
//
//  Created by Duru Alaylı on 6/4/26.
//

import Foundation
import Combine

/// The view model for PlansVIew
@MainActor
class PlansViewModel: ObservableObject {
    
    // MARK: - Properties
    
    @Published var going: [Post] = []
    @Published var past: [Post] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var optimisticDoneIds: Set<Int> = []
    @Published var deletedPostIds: Set<Int> = []
    
    init() {
        setupSocketListeners()
    }
    
    // MARK: - Sockets

    private func setupSocketListeners() {
        SocketService.shared.onNewAttendee { [weak self] postId, userDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: userDict)
                let user = try JSONDecoder().decode(User.self, from: data)
                let newAttendee = Attendee(
                    id: Int(Date().timeIntervalSince1970),
                    user: user,
                    isDone: false,
                    createdAt: ISO8601DateFormatter().string(from: Date())
                )
                if let index = self.going.firstIndex(where: { $0.id == postId }),
                   !self.going[index].attendees.contains(where: { $0.user.id == user.id }) {
                    self.going[index] = Post(
                        id: self.going[index].id, title: self.going[index].title,
                        time: self.going[index].time, going: self.going[index].going + 1,
                        author: self.going[index].author,
                        attendees: self.going[index].attendees + [newAttendee],
                        reactions: self.going[index].reactions, group: self.going[index].group,
                        imageUrl: self.going[index].imageUrl, isLocked: self.going[index].isLocked,
                        createdAt: self.going[index].createdAt
                    )
                }
                if let index = self.past.firstIndex(where: { $0.id == postId }),
                   !self.past[index].attendees.contains(where: { $0.user.id == user.id }) {
                    self.past[index] = Post(
                        id: self.past[index].id, title: self.past[index].title,
                        time: self.past[index].time, going: self.past[index].going + 1,
                        author: self.past[index].author,
                        attendees: self.past[index].attendees + [newAttendee],
                        reactions: self.past[index].reactions, group: self.past[index].group,
                        imageUrl: self.past[index].imageUrl, isLocked: self.past[index].isLocked,
                        createdAt: self.past[index].createdAt
                    )
                }
            } catch {
                Task { await self.fetchPlans() }
            }
        }

        SocketService.shared.onAttendeeLeft { [weak self] postId, userId in
            guard let self else { return }
            let currentUserId = NetworkManager.shared.currentUser?.id
            if userId == currentUserId {
                self.going.removeAll { $0.id == postId }
                return
            }
            if let index = self.going.firstIndex(where: { $0.id == postId }) {
                self.going[index] = Post(
                    id: self.going[index].id, title: self.going[index].title,
                    time: self.going[index].time, going: max(0, self.going[index].going - 1),
                    author: self.going[index].author,
                    attendees: self.going[index].attendees.filter { $0.user.id != userId },
                    reactions: self.going[index].reactions, group: self.going[index].group,
                    imageUrl: self.going[index].imageUrl, isLocked: self.going[index].isLocked,
                    createdAt: self.going[index].createdAt
                )
            }
            if let index = self.past.firstIndex(where: { $0.id == postId }) {
                self.past[index] = Post(
                    id: self.past[index].id, title: self.past[index].title,
                    time: self.past[index].time, going: max(0, self.past[index].going - 1),
                    author: self.past[index].author,
                    attendees: self.past[index].attendees.filter { $0.user.id != userId },
                    reactions: self.past[index].reactions, group: self.past[index].group,
                    imageUrl: self.past[index].imageUrl, isLocked: self.past[index].isLocked,
                    createdAt: self.past[index].createdAt
                )
            }
        }
        
        SocketService.shared.onNewPost { [weak self] postDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: postDict)
                let newPost = try JSONDecoder().decode(Post.self, from: data)
                let currentUserId = NetworkManager.shared.currentUser?.id
                guard newPost.author.id == currentUserId else { return }
                guard !self.going.contains(where: { $0.id == newPost.id }) else { return }
                self.going.insert(newPost, at: 0)
            } catch {
                Task { await self.fetchPlans() }
            }
        }
        
        SocketService.shared.onPostDeleted { [weak self] postId in
            guard let self else { return }
            let currentUserId = NetworkManager.shared.currentUser?.id
            if let post = self.going.first(where: { $0.id == postId }),
               post.author.id != currentUserId {
                self.deletedPostIds.insert(postId)
            }
            self.going.removeAll { $0.id == postId }
            self.past.removeAll { $0.id == postId }
        }

        SocketService.shared.onPostLocked { [weak self] postId in
            guard let self, let index = self.going.firstIndex(where: { $0.id == postId }) else { return }
            let p = self.going[index]
            self.going[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                imageUrl: p.imageUrl, isLocked: true, createdAt: p.createdAt)
        }

        SocketService.shared.onPostUnlocked { [weak self] postDict in
            guard let self else { return }
            guard let postId = postDict["id"] as? Int,
                  let index = self.going.firstIndex(where: { $0.id == postId }) else { return }
            let p = self.going[index]
            self.going[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                imageUrl: p.imageUrl, isLocked: false, createdAt: p.createdAt)
        }
        
        SocketService.shared.onJoinedPost { [weak self] postDict in
            guard let self else { return }
            do {
                let data = try JSONSerialization.data(withJSONObject: postDict)
                let post = try JSONDecoder().decode(Post.self, from: data)
                if !self.going.contains(where: { $0.id == post.id }) {
                    self.going.insert(post, at: 0)
                }
            } catch {
            }
        }
        
        SocketService.shared.onFriendRemoved { [weak self] userId in
            guard let self else { return }
            Task { await self.fetchPlans() }
        }
        
        SocketService.shared.onAttendeeDone { [weak self] postId, userId in
            guard let self else { return }
            if let index = self.going.firstIndex(where: { $0.id == postId }) {
                if let attendeeIndex = self.going[index].attendees.firstIndex(where: { $0.user.id == userId }) {
                    self.going[index].attendees[attendeeIndex].isDone = true
                }
            }
        }
    }
    
    // MARK: - Fetch
    
    func fetchPlans() async {
        if going.isEmpty && past.isEmpty { isLoading = true }
        do {
            if NetworkManager.shared.currentUser == nil {
                NetworkManager.shared.currentUser = try await NetworkManager.shared.fetchMe()
            }
            let all = try await NetworkManager.shared.fetchPlans()
            going = all.filter { !isUserDone(post: $0) }
            past = all.filter { isUserDone(post: $0) }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
    
    // MARK: - Completion activities
    
    func isUserDone(post: Post) -> Bool {
        post.attendees.contains {
            $0.user.id == NetworkManager.shared.currentUser?.id && $0.isDone
        }
    }

    func markDone(postId: Int) async {
        optimisticDoneIds.insert(postId)
        do {
            try await NetworkManager.shared.markPostDone(postId: postId)
            let all = try await NetworkManager.shared.fetchPlans()
            going = all.filter { !isUserDone(post: $0) }
            past = all.filter { isUserDone(post: $0) }
            optimisticDoneIds.remove(postId)
        } catch {
            optimisticDoneIds.remove(postId)
            errorMessage = error.localizedDescription
        }
    }
    
    func markPostDone(postId: Int) {
        guard let index = going.firstIndex(where: { $0.id == postId }),
              let currentUserId = NetworkManager.shared.currentUser?.id else { return }
        let post = going[index]
        let updatedAttendees = post.attendees.map { attendee in
            if attendee.user.id == currentUserId {
                return Attendee(id: attendee.id, user: attendee.user, isDone: true, createdAt: attendee.createdAt)
            }
            return attendee
        }
        let updatedPost = Post(
            id: post.id, title: post.title, time: post.time, going: post.going,
            author: post.author, attendees: updatedAttendees, reactions: post.reactions,
            group: post.group, imageUrl: post.imageUrl, isLocked: post.isLocked,
            createdAt: post.createdAt
        )
        going.removeAll { $0.id == postId }
        past.insert(updatedPost, at: 0)
    }
    
    // MARK: - Plan activities
    
    func leavePlan(postId: Int) async {
        if let index = going.firstIndex(where: { $0.id == postId }) {
            going.remove(at: index)
        }
        do {
            try await NetworkManager.shared.leavePost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPlans()
        }
    }
    
    func lockPost(postId: Int) async {
        if let index = going.firstIndex(where: { $0.id == postId }) {
            let p = going[index]
            going[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                imageUrl: p.imageUrl, isLocked: true, createdAt: p.createdAt)
        }
        do {
            try await NetworkManager.shared.lockPost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPlans()
        }
    }

    func unlockPost(postId: Int) async {
        if let index = going.firstIndex(where: { $0.id == postId }) {
            let p = going[index]
            going[index] = Post(id: p.id, title: p.title, time: p.time, going: p.going,
                                author: p.author, attendees: p.attendees, reactions: p.reactions, group: p.group,
                                imageUrl: p.imageUrl, isLocked: false, createdAt: p.createdAt)
        }
        do {
            try await NetworkManager.shared.unlockPost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPlans()
        }
    }
    
    func deletePost(postId: Int) async {
        going.removeAll { $0.id == postId }
        past.removeAll { $0.id == postId }
        do {
            try await NetworkManager.shared.deletePost(postId: postId)
        } catch {
            errorMessage = error.localizedDescription
            await fetchPlans()
        }
    }
    
    // MARK: - Retakes
    
    func retakesLeft(for postId: Int) -> Int {
        guard UserDefaults.standard.object(forKey: "retakes_\(postId)") != nil else {
            return 3
        }
        return UserDefaults.standard.integer(forKey: "retakes_\(postId)")
    }

    func useRetake(for postId: Int) {
        let current = retakesLeft(for: postId)
        UserDefaults.standard.set(max(0, current - 1), forKey: "retakes_\(postId)")
    }
    
    // MARK: - Supporting
    
    func timeAgo(from dateString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateString) else { return "" }
        let seconds = Int(Date().timeIntervalSince(date))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60)m ago" }
        if seconds < 86400 { return "\(seconds / 3600)h ago" }
        return "\(seconds / 86400)d ago"
    }
}
